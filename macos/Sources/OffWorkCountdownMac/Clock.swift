import Foundation

struct ShiftInfo {
    enum State: String { case before = "待上班", working = "上班中", finished = "已下班" }
    var state: State
    var remainingMilliseconds: Int64
    var progress: Double
}
enum WorkClock {
    static func calculate(now: Date, startMinute: Int, endMinute: Int, calendar: Calendar = .current) -> ShiftInfo {
        precondition((0..<1440).contains(startMinute) && (0..<1440).contains(endMinute) && startMinute != endMinute)
        let midnight = calendar.startOfDay(for: now)
        let minute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        var start = calendar.date(byAdding: .minute, value: startMinute, to: midnight)!
        var end = calendar.date(byAdding: .minute, value: endMinute, to: midnight)!
        let state: ShiftInfo.State
        if startMinute < endMinute {
            state = now < start ? .before : (now < end ? .working : .finished)
        } else if minute < endMinute {
            start = calendar.date(byAdding: .day, value: -1, to: start)!
            state = .working
        } else if minute >= startMinute {
            end = calendar.date(byAdding: .day, value: 1, to: end)!
            state = .working
        } else { state = .finished }
        let remaining = state == .finished ? 0 : max(0, Int64((end.timeIntervalSince(now) * 1000).rounded()))
        let progress = state == .before ? 0 : (state == .finished ? 1 : min(1, max(0, now.timeIntervalSince(start) / end.timeIntervalSince(start))))
        return ShiftInfo(state: state, remainingMilliseconds: remaining, progress: progress)
    }
    static func text(_ milliseconds: Int64) -> String {
        let ms = max(0, milliseconds), seconds = ms / 1000
        return String(format: "%02lld:%02lld:%02lld.%03lld", seconds / 3600, (seconds / 60) % 60, seconds % 60, ms % 1000)
    }
}
