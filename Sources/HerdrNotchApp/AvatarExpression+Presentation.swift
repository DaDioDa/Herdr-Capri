import HerdrNotchCore
import SwiftUI

extension AvatarExpression {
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
