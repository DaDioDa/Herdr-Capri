import CoreGraphics
import HerdrNotchCore

struct NotchGeometry: Equatable {
    let compact: NotchPresentation
    let expanded: NotchPresentation

    var hasPhysicalNotch: Bool { compact.hasPhysicalNotch }
    var notchWidth: CGFloat { compact.notchWidth }
    var topHeight: CGFloat { compact.topHeight }
    var expandedWidth: CGFloat { expanded.frame.width }
    var earWidth: CGFloat { max(0, (compact.frame.width - notchWidth) / 2) }

    func size(expansion: CGFloat, reveal: CGFloat) -> CGSize {
        let clampedExpansion = max(0, expansion)
        let clampedReveal = max(0, reveal)
        let targetWidth =
            compact.frame.width + (expanded.frame.width - compact.frame.width) * clampedExpansion
        let targetHeight =
            compact.frame.height + (expanded.frame.height - compact.frame.height) * clampedExpansion
        if hasPhysicalNotch {
            return CGSize(
                width: max(0, notchWidth + (targetWidth - notchWidth) * clampedReveal),
                height: max(0, topHeight + (targetHeight - topHeight) * clampedReveal)
            )
        }
        return CGSize(
            width: max(0, targetWidth * (0.86 + 0.14 * clampedReveal)),
            height: max(0, targetHeight * clampedReveal)
        )
    }

    func contains(_ point: CGPoint, in windowFrame: CGRect, isExpanded: Bool) -> Bool {
        let expansion: CGFloat = isExpanded ? 1 : 0
        let currentSize = size(expansion: expansion, reveal: 1)
        let rect = CGRect(origin: .zero, size: currentSize)
        let local = CGPoint(
            x: point.x - (windowFrame.midX - currentSize.width / 2),
            y: windowFrame.maxY - point.y
        )
        return NotchSurface(hasPhysicalNotch: hasPhysicalNotch, expansion: expansion)
            .path(in: rect).contains(local)
    }
}
