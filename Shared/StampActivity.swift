import ActivityKit
import Foundation

/// Live Activity mens du er innstemplet.
struct StampActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var since: Date
        var reach75: Date?
        var reach8: Date?
        var balanceExcludingDay: Int
        var lowerNorm: Int = 450
        var upperNorm: Int = 480
    }
}
