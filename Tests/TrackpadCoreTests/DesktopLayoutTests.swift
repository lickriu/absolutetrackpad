import Testing
@testable import TrackpadCore

@Test func desktopLayoutPreservesNegativeOriginsPortraitAndGaps() throws {
    let main = Area(x: 0, y: 0, width: 1920, height: 1080)
    let portrait = Area(x: -1080, y: -400, width: 1080, height: 1920)
    let above = Area(x: 200, y: -1300, width: 1600, height: 900)
    let layout = try #require(DesktopLayout(displays: [main, portrait, above]))
    #expect(layout.bounds == Area(x: -1080, y: -1300, width: 3000, height: 2820))
    let canvas = Area(x: 20, y: 10, width: 600, height: 564)
    let a = layout.project(main, into: canvas)
    let b = layout.project(portrait, into: canvas)
    let c = layout.project(above, into: canvas)
    #expect(a == Area(x: 236, y: 270, width: 384, height: 216))
    #expect(b == Area(x: 20, y: 190, width: 216, height: 384))
    #expect(c == Area(x: 276, y: 10, width: 320, height: 180))
    #expect(b.x + b.width == a.x) // touching monitors stay touching
    #expect(c.y + c.height < a.y) // a real desktop gap stays visible
}

@Test func desktopLayoutCentersUsingOneScaleAndHandlesMirroring() throws {
    let screen = Area(x: 0, y: 0, width: 1920, height: 1080)
    let layout = try #require(DesktopLayout(displays: [screen, screen]))
    let result = layout.project(screen, into: Area(x: 12, y: 12, width: 400, height: 400))
    #expect(result == Area(x: 12, y: 99.5, width: 400, height: 225))
}

@Test func displaySelectionAndDesktopPreviewUseTheSameGlobalCoordinates() throws {
    let left = Area(x: -1200, y: -300, width: 1200, height: 1920)
    let main = Area(x: 0, y: 0, width: 1920, height: 1080)
    let layout = try #require(DesktopLayout(displays: [main, left]))
    let canvas = Area(x: 0, y: 0, width: 624, height: 384)
    let preview = layout.project(left, into: canvas)
    let map = PositionMapper(input: .full, output: .full, display: left)
    #expect(preview == Area(x: 0, y: 0, width: 240, height: 384))
    #expect(map.map(Point(x: 0, y: 1)) == Point(x: -1200, y: -300))
    #expect(map.map(Point(x: 1, y: 0)) == Point(x: -1, y: 1619))
    let disconnected = try #require(DesktopLayout(displays: [main]))
    #expect(disconnected.bounds == main)
}

@Test func desktopLayoutRejectsEmptyOrInvalidDisplayGeometry() {
    #expect(DesktopLayout(displays: []) == nil)
    for invalid in [Area(x: .nan, y: 0, width: 1, height: 1),
                    Area(x: 0, y: 0, width: 0, height: 1),
                    Area(x: 0, y: 0, width: 1, height: -.infinity)] {
        #expect(DesktopLayout(displays: [.full, invalid]) == nil)
    }
}
