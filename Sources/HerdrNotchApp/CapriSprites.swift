import Foundation
import HerdrNotchCore
import ImageIO

enum CapriSprites {
    private struct SheetSpec {
        let columns: Int
        let rows: Int
        var frameCount: Int { columns * rows }
        var width: Int { columns * frameWidth }
        var height: Int { rows * frameHeight }
    }

    static let framesPerSecond: Double = 8
    private static let frameWidth = 256
    private static let frameHeight = 192
    private static let resourceBundleName = "HerdrNotch_HerdrNotchApp.bundle"

    static let frames: [AvatarExpression: [CGImage]] = {
        var loaded = Dictionary(
            uniqueKeysWithValues: AvatarExpression.allCases.map { ($0, loadFrames(for: $0)) }
        )
        if loaded[.idle]?.isEmpty == true, let fallback = loaded[.done] {
            loaded[.idle] = fallback
        }
        return loaded
    }()

    private static let resourceBundle: Bundle = {
        if let url = Bundle.main.resourceURL?.appendingPathComponent(resourceBundleName),
            let bundle = Bundle(url: url)
        {
            return bundle
        }
        return Bundle.module
    }()

    private static func sheetSpec(for expression: AvatarExpression) -> SheetSpec {
        switch expression {
        case .blocked, .done, .working:
            SheetSpec(columns: 8, rows: 3)
        case .idle:
            SheetSpec(columns: 8, rows: 7)
        }
    }

    private static func loadFrames(for expression: AvatarExpression) -> [CGImage] {
        let spec = sheetSpec(for: expression)
        guard
            let url = resourceBundle.url(
                forResource: "\(expression.rawValue)-sheet-\(spec.width)x\(spec.height)",
                withExtension: "png",
                subdirectory: "Resources"
            ),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil),
            sheet.width == spec.width,
            sheet.height == spec.height
        else { return [] }

        return (0..<spec.frameCount).compactMap { index in
            let rect = CGRect(
                x: index % spec.columns * frameWidth,
                y: index / spec.columns * frameHeight,
                width: frameWidth,
                height: frameHeight
            )
            return sheet.cropping(to: rect)
        }
    }
}
