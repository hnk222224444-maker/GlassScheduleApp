import ActivityKit
import Foundation

struct ScheduleActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var header: String
        var subject: String
        var room: String
        var timeDisplay: String
        var targetDate: Date?
        var nextSubject: String
        var nextRoom: String
        var isBreak: Bool
        var isSoon: Bool
        var accentRaw: String
    }

    var dayTitle: String
}
