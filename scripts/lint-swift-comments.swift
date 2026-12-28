import Foundation

func lintComments(in path: String) throws -> Bool {
    let url = URL(fileURLWithPath: path)
    let source = try Data(contentsOf: url)
    let firstLine = String(decoding: source.prefix { $0 != 10 }, as: UTF8.self)
    let isManifest = url == URL(fileURLWithPath: "Package.swift")
    let hasToolsVersion =
        firstLine.range(
            of: #"^// swift-tools-version: [0-9]+\.[0-9]+(?:\.[0-9]+)?\r?$"#,
            options: .regularExpression
        ) != nil

    guard
        let request = sourcekitd_request_dictionary_create(nil, nil, 0),
        let kindKey = sourcekitd_uid_get_from_cstr("key.kind"),
        let offsetKey = sourcekitd_uid_get_from_cstr("key.offset")
    else {
        FileHandle.standardError.write(Data("\(path): error: Could not initialize SourceKit.\n".utf8))
        return false
    }
    defer { sourcekitd_request_release(request) }
    sourcekitd_request_dictionary_set_uid(
        request,
        sourcekitd_uid_get_from_cstr("key.request"),
        sourcekitd_uid_get_from_cstr("source.request.editor.open")
    )
    sourcekitd_request_dictionary_set_string(request, sourcekitd_uid_get_from_cstr("key.name"), url.path)
    sourcekitd_request_dictionary_set_string(request, sourcekitd_uid_get_from_cstr("key.sourcefile"), url.path)
    sourcekitd_request_dictionary_set_int64(request, sourcekitd_uid_get_from_cstr("key.enablesyntaxmap"), 1)

    guard let response = sourcekitd_send_request_sync(request) else {
        FileHandle.standardError.write(Data("\(path): error: SourceKit returned no response.\n".utf8))
        return false
    }
    defer { sourcekitd_response_dispose(response) }
    guard !sourcekitd_response_is_error(response) else {
        let description = String(cString: sourcekitd_response_error_get_description(response))
        FileHandle.standardError.write(Data("\(path): error: \(description)\n".utf8))
        return false
    }

    let syntax = sourcekitd_variant_dictionary_get_value(
        sourcekitd_response_get_value(response),
        sourcekitd_uid_get_from_cstr("key.syntaxmap")
    )
    var isClean = true
    for index in 0..<sourcekitd_variant_array_get_count(syntax) {
        let token = sourcekitd_variant_array_get_value(syntax, index)
        guard let kind = sourcekitd_variant_dictionary_get_uid(token, kindKey) else { continue }
        let type = String(cString: sourcekitd_uid_get_string_ptr(kind))
        guard
            type.hasPrefix("source.lang.swift.syntaxtype.comment")
                || type.hasPrefix("source.lang.swift.syntaxtype.doccomment")
        else { continue }

        let offset = Int(sourcekitd_variant_dictionary_get_int64(token, offsetKey))
        if offset == 0 && isManifest && hasToolsVersion {
            continue
        }
        let line = source.prefix(offset).count { $0 == 10 } + 1
        FileHandle.standardError.write(Data("\(path):\(line): error: Comments are not allowed.\n".utf8))
        isClean = false
    }
    return isClean
}

sourcekitd_initialize()
var isClean = true
for path in CommandLine.arguments.dropFirst() {
    do {
        if try !lintComments(in: path) {
            isClean = false
        }
    } catch {
        FileHandle.standardError.write(Data("\(path): error: \(error.localizedDescription)\n".utf8))
        isClean = false
    }
}
sourcekitd_shutdown()
exit(isClean ? 0 : 1)
