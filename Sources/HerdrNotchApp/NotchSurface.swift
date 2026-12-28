import SwiftUI

struct NotchSurface: Shape {
    let hasPhysicalNotch: Bool
    var expansion: CGFloat

    var animatableData: CGFloat {
        get { expansion }
        set { expansion = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let bottom = max(0, min(12 + max(0, expansion) * 8, rect.height / 2, rect.width / 2))
        let top = hasPhysicalNotch ? 0 : bottom
        return UnevenRoundedRectangle(
            topLeadingRadius: top,
            bottomLeadingRadius: bottom,
            bottomTrailingRadius: bottom,
            topTrailingRadius: top
        ).path(in: rect)
    }
}
