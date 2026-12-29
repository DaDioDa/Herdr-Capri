import HerdrNotchCore
import SwiftUI

extension AvatarExpression {
    static let summaryCases: [AvatarExpression] = [.blocked, .done, .working]

    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .blocked: Color(red: 251 / 255, green: 73 / 255, blue: 52 / 255)
        case .done: Color(red: 184 / 255, green: 187 / 255, blue: 38 / 255)
        case .working: Color(red: 131 / 255, green: 165 / 255, blue: 152 / 255)
        case .idle: Color(red: 168 / 255, green: 153 / 255, blue: 132 / 255)
        }
    }

    var symbol: String {
        switch self {
        case .blocked: "!"
        case .done: "✓"
        case .working: "•"
        case .idle: "·"
        }
    }
}

extension ContextUsageLevel {
    var color: Color {
        switch self {
        case .normal: .white.opacity(0.56)
        case .warning: Color(red: 250 / 255, green: 189 / 255, blue: 47 / 255)
        case .critical: Color(red: 251 / 255, green: 73 / 255, blue: 52 / 255)
        }
    }
}
