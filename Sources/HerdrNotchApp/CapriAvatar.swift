import HerdrNotchCore
import ImageIO
import SwiftUI

enum Expression: String, CaseIterable {
    case blocked
    case done
    case working

    init(_ expression: AvatarExpression) {
        switch expression {
        case .blocked: self = .blocked
        case .done: self = .done
        case .working: self = .working
        }
    }

    var avatarExpression: AvatarExpression {
        switch self {
        case .blocked: .blocked
        case .done: .done
        case .working: .working
        }
    }

    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .blocked: Color(red: 251 / 255, green: 73 / 255, blue: 52 / 255)
        case .done: Color(red: 184 / 255, green: 187 / 255, blue: 38 / 255)
        case .working: Color(red: 131 / 255, green: 165 / 255, blue: 152 / 255)
        }
    }

    var symbol: String {
        switch self {
        case .blocked: "!"
        case .done: "✓"
        case .working: "•"
        }
    }
}

enum CapriSprites {
    static let frames: [Expression: [CGImage]] = Dictionary(
        uniqueKeysWithValues: Expression.allCases.map { ($0, loadFrames(for: $0)) }
    )

    private static let resourceBundle: Bundle = {
        if let url = Bundle.main.resourceURL?.appendingPathComponent("HerdrNotch_HerdrNotchApp.bundle"),
            let bundle = Bundle(url: url)
        {
            return bundle
        }
        return Bundle.module
    }()

    private static func loadFrames(for expression: Expression) -> [CGImage] {
        guard
            let url = resourceBundle.url(
                forResource: "\(expression.rawValue)-sheet-2048x576",
                withExtension: "png",
                subdirectory: "Resources"
            ),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil),
            sheet.width == 2048,
            sheet.height == 576
        else { return [] }

        return (0..<24).compactMap { index in
            sheet.cropping(to: CGRect(x: index % 8 * 256, y: index / 8 * 192, width: 256, height: 192))
        }
    }
}

struct CapriAvatar: View {
    let expression: Expression
    let width: CGFloat
    let startedAt: Date

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1.0 / 8)) { context in
            if let frames = CapriSprites.frames[expression], frames.count == 24 {
                let elapsed = max(0, context.date.timeIntervalSince(startedAt))
                let index = Int(elapsed * 8) % frames.count
                Image(decorative: frames[index], scale: 1)
                    .resizable()
                    .interpolation(.high)
            }
        }
        .frame(width: width, height: width * 3 / 4)
        .accessibilityLabel("Capri, \(expression.title)")
    }
}
