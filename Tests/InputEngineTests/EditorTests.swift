import Testing
import TrackpadCore
@testable import AbsoluteTrackpad

@Test func editingSizePreservesCenterUntilAnEdgeIsReached() {
    var area = Area.full
    area[.width] = 0.5
    area[.height] = 0.25
    #expect(area.center == Area.full.center)
    area[.centerX] = 1
    area[.centerY] = -1
    #expect(area == Area(x: 0.5, y: 0, width: 0.5, height: 0.25))
    area[.width] = 4
    area[.height] = 0
    #expect(area.width == 1 && area.height == 0.01 && area.isValidRegion)
    let saved = area
    area[.centerX] = .nan
    #expect(area == saved)
}

@Test func allFourHandlesKeepTheOppositeCornerFixed() {
    for right in [true, false] {
        for bottom in [true, false] {
            let crop = Area.full.resized(right: right, bottom: bottom,
                                         dx: right ? -0.25 : 0.25, dy: bottom ? -0.5 : 0.5)
            #expect(crop == Area(x: right ? 0 : 0.25, y: bottom ? 0 : 0.5, width: 0.75, height: 0.5))
            #expect(crop.resized(right: right, bottom: bottom, dx: right ? 2 : -2, dy: bottom ? 2 : -2) == .full)
            let smallest = crop.resized(right: right, bottom: bottom, dx: right ? -2 : 2, dy: bottom ? -2 : 2)
            #expect(smallest.width == 0.01 && smallest.height == 0.01)
            #expect(smallest.isValidRegion)
        }
    }
}

@Test func livePreviewUsesTheActualDisplayAndRespectsContactOwnership() {
    let mapper = PositionMapper(input: .full, output: Area(x: 0.25, y: 0, width: 0.5, height: 1),
                                display: Area(x: -1024, y: -512, width: 1024, height: 512))
    let contacts = [Contact(id: 1, position: Point(x: 0, y: 1)), Contact(id: 2, position: Point(x: 1, y: 0))]
    var frame = InputSnapshot(contacts: contacts)
    #expect(frame.previewPoint(using: mapper) == Point(x: 0.25, y: 0))
    frame.active = true
    frame.ownerID = 2
    #expect(frame.previewPoint(using: mapper) == Point(x: 767.0/1024, y: 511.0/512))
    frame.contacts.removeLast()
    frame.ownerID = nil
    #expect(frame.previewPoint(using: mapper) == nil)
}
