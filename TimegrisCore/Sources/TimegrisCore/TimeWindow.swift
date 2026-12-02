import Foundation

/// Tidsvindu i døgnet der automatisk stempling er lov. Kun hverdager.
public struct TimeWindow: Sendable, Equatable, Codable {
    /// Minutter etter midnatt.
    public var startMinute: Int
    public var endMinute: Int

    public init(startMinute: Int, endMinute: Int) {
        self.startMinute = startMinute
        self.endMinute = endMinute
    }

    public init(from start: (Int, Int), to end: (Int, Int)) {
        self.init(startMinute: start.0 * 60 + start.1, endMinute: end.0 * 60 + end.1)
    }

    public static let defaultIn = TimeWindow(from: (5, 0), to: (10, 0))
    public static let defaultOut = TimeWindow(from: (13, 0), to: (20, 0))

    public func contains(_ date: Date, calendar: Calendar = .oslo) -> Bool {
        if calendar.isDateInWeekend(date) { return false }
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return minute >= startMinute && minute < endMinute
    }
}
