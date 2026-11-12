import Foundation
import Testing
@testable import TrackpadCore

@Test func mapsCornersAndFlipsY() {
    let map = PositionMapper(input: .full, output: .full, display: Area(x: 0, y: 0, width: 1920, height: 1080))
    #expect(map.map(Point(x: 0, y: 1)) == Point(x: 0, y: 0))
    #expect(map.map(Point(x: 1, y: 0)) == Point(x: 1919, y: 1079))
}

@Test func mapsCroppedAreasOnNegativeOriginDisplay() {
    let map = PositionMapper(input: Area(x: 0.25, y: 0.25, width: 0.5, height: 0.5),
                             output: Area(x: 0.1, y: 0.1, width: 0.8, height: 0.8),
                             display: Area(x: -1600, y: -100, width: 1600, height: 1000))
    #expect(map.map(Point(x: 0, y: 1)) == Point(x: -1440, y: 0))
    #expect(map.map(Point(x: 1, y: 0)) == Point(x: -161, y: 799))
}

@Test func rejectsInvalidGeometry() {
    let map = PositionMapper(input: Area(x: 0, y: 0, width: 0, height: 1), output: .full, display: .full)
    #expect(map.map(Point(x: 0.5, y: 0.5)) == nil)
    let valid = PositionMapper(input: .full, output: .full, display: .full)
    #expect(valid.map(Point(x: .nan, y: 0.5)) == nil)
}

@Test func fitsAreaWithoutMovingCenter() {
    let fitted = Area.full.fitting(aspectRatio: 16/9, surfaceAspectRatio: 1.5)
    #expect(abs(fitted.width/fitted.height*1.5 - 16/9) < 0.00001)
    #expect(fitted.center == Area.full.center)
    #expect(fitted.isValidRegion)
}

@Test func contactOwnershipNeedsFreshTouchAfterLift() {
    var tracker = ContactTracker()
    let a = Contact(id: 1, position: Point(x: 0.1, y: 0.2))
    let b = Contact(id: 2, position: Point(x: 0.8, y: 0.7))
    #expect(tracker.update([a]) == a)
    #expect(tracker.update([b, a]) == a)
    #expect(tracker.update([b]) == nil)
    #expect(tracker.update([b]) == nil)
    #expect(tracker.update([]) == nil)
    #expect(tracker.update([b]) == b)
    tracker.reset()
    #expect(tracker.ownerID == nil)
}

@Test func configurationRoundTripsAndRejectsInvalidData() throws {
    var config = Configuration()
    config.displayID = 3
    #expect(try Configuration.decode(config.encoded()) == config)
    config.inputArea.width = -1
    #expect(throws: ConfigurationError.self) { try config.encoded() }
    #expect(throws: (any Error).self) { try Configuration.decode(Data("{}".utf8)) }
    let encoded = try Configuration().encoded()
    #expect(!String(decoding: encoded, as: UTF8.self).contains("enabled"))
}
