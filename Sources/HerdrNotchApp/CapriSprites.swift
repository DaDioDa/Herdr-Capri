import Foundation
import HerdrNotchCore
import ImageIO

enum CapriSprites {
    static let frameCount = 24
    static let framesPerSecond: Double = 8
    private static let sheetColumns = 8
    private static let frameWidth = 256
    private static let frameHeight = 192
    private static let sheetWidth = 2048
    private static let sheetHeight = 576
    private static let resourceBundleName = "HerdrNotch_HerdrNotchApp.bundle"

    static let frames: [AvatarExpression: [CGImage]] = Dictionary(
        uniqueKeysWithValues: AvatarExpression.allCases.map { ($0, loadFrames(for: $0)) }
    )

    private static let resourceBundle: Bundle = {
        if let url = Bundle.main.resourceURL?.appendingPathComponent(resourceBundleName),
            let bundle = Bundle(url: url)
        {
            return bundle
        }
        return Bundle.module
    }()

    private static func loadFrames(for expression: AvatarExpression) -> [CGImage] {
        guard
            let url = resourceBundle.url(
                forResource: "\(expression.rawValue)-sheet-\(sheetWidth)x\(sheetHeight)",
                withExtension: "png",
                subdirectory: "Resources"
            ),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil),
            sheet.width == sheetWidth,
            sheet.height == sheetHeight
        else { return [] }

        return (0..<frameCount).compactMap { index in
            let rect = CGRect(
                x: index % sheetColumns * frameWidth,
                y: index / sheetColumns * frameHeight,
                width: frameWidth,
                height: frameHeight
            )
            return sheet.cropping(to: rect)
        }
    }
}
