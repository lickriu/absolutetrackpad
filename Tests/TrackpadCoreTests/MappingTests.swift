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

@Test func mapsAnOffCenterTrackpadCropAcrossADifferentlyShapedScreenCrop() {
    let map = PositionMapper(input: Area(x: 0.125, y: 0.5, width: 0.25, height: 0.125),
                             output: Area(x: 0.5, y: 0.25, width: 0.125, height: 0.5),
                             display: Area(x: -2000, y: 100, width: 1600, height: 1000))
    #expect(map.map(Point(x: 0.125, y: 0.5)) == Point(x: -1200, y: 350))
    #expect(map.map(Point(x: 0.25, y: 0.4375)) == Point(x: -1100.5, y: 599.5))
    #expect(map.map(Point(x: 0.375, y: 0.375)) == Point(x: -1001, y: 849))
}

@Test func legacyAspectLockDoesNotDiscardSavedAreas() throws {
    let saved = Data("""
    {
        "version": 1,
        "displayID": 2,
        "inputArea": {"x": 0.25, "y": 0.125, "width": 0.5, "height": 0.25},
        "outputArea": {"x": 0.125, "y": 0.25, "width": 0.25, "height": 0.5},
        "lockAspectRatio": true,
        "shortcut": {"keyCode": 53, "command": true, "option": false, "control": true, "shift": false}
    }
    """.utf8)
    let configuration = try Configuration.decode(saved)
    #expect(configuration.displayID == 2)
    #expect(configuration.inputArea == Area(x: 0.25, y: 0.125, width: 0.5, height: 0.25))
    #expect(configuration.outputArea == Area(x: 0.125, y: 0.25, width: 0.25, height: 0.5))
    #expect(try Configuration.decode(configuration.encoded()) == configuration)
    #expect(Configuration().inputArea == .full)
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

@Test func replacingContactDoesNotRequireAnEmptyFrame() {
    var tracker = ContactTracker()
    let first = Contact(id: 5, position: Point(x: 0.2, y: 0.3))
    let replacement = Contact(id: 6, position: Point(x: 0.7, y: 0.8))
    #expect(tracker.update([first]) == first)
    #expect(tracker.update([replacement]) == replacement)
}

@Test func cropEdgesCannotLeakOntoAnotherMonitor() {
    let display = Area(x: -2056, y: 400, width: 2056, height: 1329)
    let output = Area(x: 0.2, y: 0.15, width: 0.65, height: 0.7)
    let map = PositionMapper(input: Area(x: 0.1, y: 0.2, width: 0.7, height: 0.6), output: output, display: display)
    for x in stride(from: -0.5, through: 1.5, by: 0.1) {
        for y in stride(from: -0.5, through: 1.5, by: 0.1) {
            let point = map.map(Point(x: x, y: y))!
            #expect(point.x >= display.x+output.x*display.width)
            #expect(point.x < display.x+(output.x+output.width)*display.width)
            #expect(point.y >= display.y+output.y*display.height)
            #expect(point.y < display.y+(output.y+output.height)*display.height)
        }
    }
}

@Test func futureConfigurationsAndUnusableShortcutsAreRejected() throws {
    var future = Configuration(); future.version = 999
    #expect(throws: ConfigurationError.self) { try Configuration.decode(JSONEncoder().encode(future)) }
    var noEmergency = Configuration()
    noEmergency.shortcut = EmergencyShortcut(command: false, control: false)
    #expect(!noEmergency.isValid)
    #expect(throws: ConfigurationError.self) { try noEmergency.encoded() }
}

@Test func aNewFingerCanTakeOverWhileAnOlderFingerRests() {
    var tracker = ContactTracker()
    let a = Contact(id: 1, position: Point(x: 0.2, y: 0.4))
    let b = Contact(id: 2, position: Point(x: 0.3, y: 0.5))
    let c = Contact(id: 3, position: Point(x: 0.4, y: 0.6))
    #expect(tracker.update([a, b]) == a)
    #expect(tracker.update([b, a]) == a)
    #expect(tracker.update([b, c]) == c)
    #expect(tracker.update([b]) == nil)
    tracker.reset()
    #expect(tracker.update([b]) == b)
}
