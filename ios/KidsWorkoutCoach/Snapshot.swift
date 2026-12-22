import Foundation

/// What bridge.js reports after every call. Field names match it.
struct Snapshot: Decodable, Equatable {
    var status: String
    var mode: String?
    var notice: String?
    var level: Int
    var levels: [Level]
    var levelSessions: Int
    var sessionsNeeded: Int
    var canAdvance: Bool
    var theme: String
    var themes: [Story]
    var week: [Day]
    var title: String
    var minutes: Int
    var slots: [Slot]
    var safety: [String]
    var index: Int
    var finishedCount: Int
    var remainingMs: Double?
    var restLabel: String
    var completed: Int
    var skipped: Int
    var elapsedMs: Double

    var isIdle: Bool { status == "idle" }
    var isFinished: Bool { status == "finished" }
    var isPaused: Bool { status == "paused" }
    var isConfirmingEnd: Bool { status == "confirmEnd" }
    var isResting: Bool { mode == "rest" }
    var current: Slot? { slots.indices.contains(index) ? slots[index] : nil }
    var next: Slot? { slots.indices.contains(index + 1) ? slots[index + 1] : nil }
}

struct Level: Decodable, Equatable, Identifiable {
    var id: Int
    var name: String
    var locked: Bool
}

struct Story: Decodable, Equatable, Identifiable {
    var id: String
    var name: String
    var focus: String
    var intro: String
}

struct Day: Decodable, Equatable, Identifiable {
    var key: String
    var day: Int
    var weekday: String
    var today: Bool
    var done: Bool
    var id: String { key }
}

struct Slot: Decodable, Equatable, Identifiable {
    var id: String
    var name: String
    var phase: String
    var label: String
    var timed: Bool
    var perSide: Bool
    var seconds: Int
    var note: String
    var caution: String
    var demoUrl: String

    /// The YouTube id of the demo, or nil when this slot shows none.
    var videoID: String? {
        guard let id = URLComponents(string: demoUrl)?.queryItems?.first(where: { $0.name == "v" })?.value,
              id.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil else { return nil }
        return id
    }
}
