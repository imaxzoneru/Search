import XCTest
@testable import Search

/// Float the video on its own › Another window covers the video
/// (CoverSensor.swift). What it does with the video: Tests/float_covered.py.
@MainActor
final class CoverSensorTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testOverTheMiddleOfTheVideo() {
        let middle = CoverSensor.middle(of: CGRect(x: 100, y: 200, width: 640, height: 360))
        XCTAssertEqual(middle, CGRect(x: 380, y: 357.5, width: 80, height: 45))
    }

    func testRidesOnTheWindowAndLetsClicksThrough() throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let sensor = CoverSensor()
        sensor.put(over: CGRect(x: 100, y: 100, width: 640, height: 360), on: window)
        let pane = try XCTUnwrap(window.childWindows?.first)
        XCTAssertTrue(pane.ignoresMouseEvents)
        XCTAssertFalse(pane.isOpaque || pane.canBecomeKey)
        sensor.remove()
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }

    func testALineOfItsOwnOffUnlessTurnedOn() {
        let saved = Store.settings.object(forKey: CoverSensor.key)
        defer { Store.settings.set(saved, forKey: CoverSensor.key) }
        Store.settings.removeObject(forKey: CoverSensor.key)
        XCTAssertFalse(Preferences().floatsCovered)
        XCTAssertEqual(SettingsIndex.item(CoverSensor.key)?.within, "float.own")
        XCTAssertTrue(SettingsIndex.find("covered").contains { $0.id == CoverSensor.key })
    }
}
