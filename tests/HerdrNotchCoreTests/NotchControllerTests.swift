import CoreGraphics
import HerdrNotchCore
import Testing

struct NotchControllerTests {
    @Test func physicalNotchUsesGapBetweenAuxiliaryAreas() {
        let screen = NotchScreen(
            id: 1,
            frame: CGRect(x: -1512, y: 120, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37,
            auxiliaryTopLeftArea: CGRect(x: -1512, y: 1065, width: 641, height: 37),
            auxiliaryTopRightArea: CGRect(x: -671, y: 1065, width: 671, height: 37)
        )
        var controller = NotchController()

        let presentation = controller.update(screens: [screen], pointer: .zero, mode: .hidden)

        #expect(presentation?.hasPhysicalNotch == true)
        #expect(presentation?.frame == CGRect(x: -871, y: 1065, width: 200, height: 37))
    }

    @Test func notchModesKeepTheSurfaceAtTheTopOfTheDisplay() {
        let screen = NotchScreen(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1440, height: 932),
            menuBarHeight: 28,
            topSafeAreaInset: 28
        )
        var controller = NotchController()
        let hidden = controller.update(screens: [screen], pointer: .zero, mode: .hidden)
        let compact = controller.update(screens: [screen], pointer: .zero, mode: .compact)
        let expanded = controller.update(screens: [screen], pointer: .zero, mode: .expanded)

        #expect(hidden?.hitRect == hidden?.frame)
        #expect(hidden?.hitRect.height == screen.topSafeAreaInset)
        #expect(compact?.frame.maxY == screen.frame.maxY)
        #expect(compact?.hitRect.height == screen.topSafeAreaInset)
        #expect(expanded?.frame.maxY == screen.frame.maxY)
        #expect(expanded?.hitRect.height == 144)
    }
}
