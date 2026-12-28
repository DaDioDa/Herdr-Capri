import CoreGraphics
import HerdrNotchCore
import Testing

struct NotchScreenGeometryTests {
    @Test func physicalNotchFallsBackToCenteredDefaultWidthWhenAuxiliaryAreasAreInvalid() {
        let missingAreas = NotchScreen(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37
        )
        let invertedAreas = NotchScreen(
            id: 2,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37,
            auxiliaryTopLeftArea: CGRect(x: 0, y: 945, width: 800, height: 37),
            auxiliaryTopRightArea: CGRect(x: 750, y: 945, width: 762, height: 37)
        )
        var controller = NotchController()

        let fromMissing = controller.update(screens: [missingAreas], pointer: .zero, mode: .hidden)
        let fromInverted = controller.update(screens: [invertedAreas], pointer: .zero, mode: .hidden)

        #expect(fromMissing?.hasPhysicalNotch == true)
        #expect(fromMissing?.notchWidth == 200)
        #expect(fromMissing?.frame == CGRect(x: 656, y: 945, width: 200, height: 37))
        #expect(fromInverted?.hasPhysicalNotch == true)
        #expect(fromInverted?.notchWidth == 200)
        #expect(fromInverted?.frame == CGRect(x: 656, y: 945, width: 200, height: 37))
    }

    @Test func nonNotchedDisplayRendersCenteredTopPillAndClampsCollapsedHitRectToMenuBar() {
        let external = NotchScreen(
            id: 2,
            frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440),
            menuBarHeight: 24,
            topSafeAreaInset: 0
        )
        var controller = NotchController()

        let hidden = controller.update(screens: [external], pointer: CGPoint(x: 2000, y: 500), mode: .hidden)
        let compact = controller.update(screens: [external], pointer: CGPoint(x: 2000, y: 500), mode: .compact)
        let expanded = controller.update(screens: [external], pointer: CGPoint(x: 2000, y: 500), mode: .expanded)

        #expect(hidden?.hasPhysicalNotch == false)
        #expect(hidden?.notchWidth == 0)
        #expect(hidden?.frame.height == 0)
        #expect(hidden?.hitRect == CGRect(x: 2692, y: 1416, width: 200, height: 24))
        #expect(hidden?.hitRect.minY == external.frame.maxY - external.menuBarHeight)

        #expect(compact?.hasPhysicalNotch == false)
        #expect(compact?.notchWidth == 0)
        #expect(compact?.topHeight == 24)
        #expect(compact?.frame == CGRect(x: 2720, y: 1416, width: 144, height: 24))
        #expect(compact?.hitRect == CGRect(x: 2720, y: 1416, width: 144, height: 24))
        #expect(compact?.hitRect.minY == external.frame.maxY - external.menuBarHeight)

        #expect(expanded?.hasPhysicalNotch == false)
        #expect(expanded?.frame == CGRect(x: 2580, y: 1300, width: 424, height: 140))
        #expect(expanded?.hitRect == CGRect(x: 2580, y: 1300, width: 424, height: 140))
    }

    @Test func followMouseSwitchesDisplayWhileCollapsedIncludingTopEdgePointer() {
        let builtin = NotchScreen(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37
        )
        let external = NotchScreen(
            id: 2,
            frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440),
            menuBarHeight: 24,
            topSafeAreaInset: 0
        )
        let screens = [builtin, external]
        var controller = NotchController()

        let hiddenOnBuiltin = controller.update(screens: screens, pointer: CGPoint(x: 400, y: 500), mode: .hidden)
        let hiddenOnExternal = controller.update(screens: screens, pointer: CGPoint(x: 2200, y: 500), mode: .hidden)
        let compactOnBuiltin = controller.update(screens: screens, pointer: CGPoint(x: 700, y: 500), mode: .compact)
        let compactOnExternalTopEdge = controller.update(
            screens: screens,
            pointer: CGPoint(x: 2200, y: 1440),
            mode: .compact
        )

        #expect(hiddenOnBuiltin?.screenID == 1)
        #expect(hiddenOnExternal?.screenID == 2)
        #expect(compactOnBuiltin?.screenID == 1)
        #expect(compactOnExternalTopEdge?.screenID == 2)
    }

    @Test func followMouseLocksDisplayWhileExpandedAndResumesWhenCollapsed() {
        let builtin = NotchScreen(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37
        )
        let external = NotchScreen(
            id: 2,
            frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440),
            menuBarHeight: 24,
            topSafeAreaInset: 0
        )
        let screens = [builtin, external]
        var controller = NotchController()

        _ = controller.update(screens: screens, pointer: CGPoint(x: 500, y: 500), mode: .compact)
        let expandedOnBuiltin = controller.update(screens: screens, pointer: CGPoint(x: 500, y: 500), mode: .expanded)
        let lockedWhilePointerOnExternal = controller.update(
            screens: screens,
            pointer: CGPoint(x: 2400, y: 700),
            mode: .expanded
        )
        let switchedAfterCollapseToCompact = controller.update(
            screens: screens,
            pointer: CGPoint(x: 2400, y: 700),
            mode: .compact
        )
        let expandedOnExternal = controller.update(
            screens: screens,
            pointer: CGPoint(x: 2400, y: 700),
            mode: .expanded
        )
        let lockedOnExternal = controller.update(
            screens: screens,
            pointer: CGPoint(x: 500, y: 500),
            mode: .expanded
        )
        let switchedAfterCollapseToHidden = controller.update(
            screens: screens,
            pointer: CGPoint(x: 500, y: 500),
            mode: .hidden
        )

        #expect(expandedOnBuiltin?.screenID == 1)
        #expect(lockedWhilePointerOnExternal?.screenID == 1)
        #expect(switchedAfterCollapseToCompact?.screenID == 2)
        #expect(expandedOnExternal?.screenID == 2)
        #expect(lockedOnExternal?.screenID == 2)
        #expect(switchedAfterCollapseToHidden?.screenID == 1)
    }

    @Test func displayHotPlugMovesLockedExpandedPanelOntoRemainingDisplay() {
        let builtin = NotchScreen(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37
        )
        let external = NotchScreen(
            id: 2,
            frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440),
            menuBarHeight: 24,
            topSafeAreaInset: 0
        )
        var controller = NotchController()

        _ = controller.update(screens: [builtin, external], pointer: CGPoint(x: 2400, y: 700), mode: .compact)
        let lockedExternal = controller.update(
            screens: [builtin, external],
            pointer: CGPoint(x: 2400, y: 700),
            mode: .expanded
        )
        let afterUnplug = controller.update(
            screens: [builtin],
            pointer: CGPoint(x: 2400, y: 700),
            mode: .expanded
        )
        let afterAllRemoved = controller.update(
            screens: [],
            pointer: CGPoint(x: 2400, y: 700),
            mode: .expanded
        )
        let afterReplug = controller.update(
            screens: [external],
            pointer: CGPoint(x: 2400, y: 700),
            mode: .compact
        )

        #expect(lockedExternal?.screenID == 2)
        #expect(afterUnplug?.screenID == 1)
        #expect(builtin.frame.contains(afterUnplug?.frame ?? .null))
        #expect(afterAllRemoved == nil)
        #expect(afterReplug?.screenID == 2)
        #expect(external.frame.contains(afterReplug?.frame ?? .null))
    }

    @Test func resolutionChangeClampsPanelBoundsInsideDisplayFrame() {
        let wide = NotchScreen(
            id: 2,
            frame: CGRect(x: 100, y: 50, width: 1920, height: 1080),
            menuBarHeight: 24,
            topSafeAreaInset: 0
        )
        let narrow = NotchScreen(
            id: 2,
            frame: CGRect(x: 100, y: 50, width: 320, height: 240),
            menuBarHeight: 24,
            topSafeAreaInset: 0
        )
        var controller = NotchController()

        _ = controller.update(screens: [wide], pointer: CGPoint(x: 500, y: 500), mode: .expanded)
        let resized = controller.update(screens: [narrow], pointer: CGPoint(x: 500, y: 500), mode: .expanded)

        #expect(resized?.screenID == 2)
        #expect(resized?.frame == CGRect(x: 100, y: 150, width: 320, height: 140))
        #expect(resized?.hitRect == CGRect(x: 100, y: 150, width: 320, height: 140))
        #expect(narrow.frame.contains(resized?.frame ?? .null))
    }
}
