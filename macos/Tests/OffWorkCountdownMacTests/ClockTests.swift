import XCTest
@testable import OffWorkCountdownMac
final class ClockTests: XCTestCase {
    var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    func at(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: hour, minute: minute, second: second))! }
    func testDayShift() {
        let before = WorkClock.calculate(now: at(8, 0), startMinute: 540, endMinute: 1080, calendar: calendar)
        XCTAssertEqual(before.state, .before); XCTAssertEqual(before.remainingMilliseconds, 36_000_000)
        let middle = WorkClock.calculate(now: at(13, 30), startMinute: 540, endMinute: 1080, calendar: calendar)
        XCTAssertEqual(middle.progress, 0.5, accuracy: 0.0001)
        XCTAssertEqual(WorkClock.calculate(now: at(18, 0), startMinute: 540, endMinute: 1080, calendar: calendar).remainingMilliseconds, 0)
    }
    func testNightShift() {
        let late = WorkClock.calculate(now: at(23, 0), startMinute: 1320, endMinute: 360, calendar: calendar)
        XCTAssertEqual(late.state, .working); XCTAssertEqual(late.remainingMilliseconds, 25_200_000)
        let early = WorkClock.calculate(now: at(2, 0), startMinute: 1320, endMinute: 360, calendar: calendar)
        XCTAssertEqual(early.progress, 0.5, accuracy: 0.0001)
        XCTAssertEqual(WorkClock.calculate(now: at(6, 0), startMinute: 1320, endMinute: 360, calendar: calendar).state, .finished)
    }
    func testFormat() { XCTAssertEqual(WorkClock.text(3_661_007), "01:01:01.007"); XCTAssertEqual(WorkClock.text(-1), "00:00:00.000") }
}
