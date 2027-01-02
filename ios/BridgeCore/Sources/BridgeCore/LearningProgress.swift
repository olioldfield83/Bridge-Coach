import Foundation

public enum PracticeArea: String, CaseIterable, Codable, Sendable {
    case opening, response, rebid, competition, takeout, auction, lead, declarer, advanced, defence

    public var title: String {
        switch self {
        case .opening: "Opening bids"
        case .response: "Responses"
        case .rebid: "Opener’s rebids"
        case .competition: "Competitive bidding"
        case .takeout: "Takeout doubles"
        case .auction: "Guided auctions"
        case .lead: "Opening leads"
        case .declarer: "Declarer play"
        case .defence: "Defence"
        case .advanced: "Advanced bidding"
        }
    }
}

public struct PracticeTotals: Codable, Sendable, Equatable {
    public fileprivate(set) var hands = 0
    public fileprivate(set) var successes = 0
    public var rate: Double? {
        hands == 0 ? nil : Double(successes) / Double(hands)
    }
}

public struct PracticeResult: Codable, Sendable {
    public let area: PracticeArea
    public let success: Bool
    public let date: Date
    public let contract: String?
}

/// Ephemeral guard owned by one dealt exercise. Keep it on retry and
/// replay. Replace it only when dealing a different hand.
public struct HandAttempt: Sendable {
    private var recorded = false
    private var decisions: [Int: Bool] = [:]

    public init() {}

    public mutating func noteCall(at position: Int, accepted: Bool) {
        if decisions[position] == nil { decisions[position] = accepted }
    }

    public mutating func finishAuction() -> PracticeResult? {
        guard !decisions.isEmpty else { return nil }
        return finish(.auction, success: !decisions.values.contains(false))
    }

    public mutating func finish(_ area: PracticeArea, success: Bool, contract: String? = nil) -> PracticeResult? {
        guard !recorded else { return nil }
        recorded = true
        return PracticeResult(area: area, success: success, date: Date(), contract: contract)
    }
}

public struct LearningProgress: Codable, Sendable {
    private static let key = "bridgeCoach.learning.v1"
    public static let historyLimit = 20
    public var course = CourseProgress()
    public var session = PracticeSession()
    private var totals: [String: PracticeTotals] = [:]
    public private(set) var recent: [PracticeResult] = []

    public init() {}

    public func stats(_ area: PracticeArea) -> PracticeTotals {
        totals[area.rawValue] ?? PracticeTotals()
    }

    public var hands: Int { totals.values.reduce(0) { $0 + $1.hands } }

    public mutating func add(_ result: PracticeResult) {
        var count = stats(result.area)
        count.hands += 1
        if result.success { count.successes += 1 }
        totals[result.area.rawValue] = count
        recent.insert(result, at: 0)
        if recent.count > Self.historyLimit { recent.removeLast() }
    }

    // Compare like-for-like decisions only. Contract outcomes and entire
    // auctions have different denominators and are shown separately.
    public var comparison: (strongest: [PracticeArea], practise: [PracticeArea])? {
        let eligible = PracticePlan.topics.filter {
            stats($0).hands >= 5
        }
        let rates = eligible.compactMap { stats($0).rate }
        guard let high = rates.max(), let low = rates.min(), high > low else { return nil }
        return (eligible.filter { stats($0).rate == high }, eligible.filter { stats($0).rate == low })
    }

    public static func load(from defaults: UserDefaults) -> Self {
        guard let data = defaults.data(forKey: key),
              var saved = try? JSONDecoder().decode(Self.self, from: data),
              saved.recent.count <= historyLimit,
              saved.totals.allSatisfy({ name, value in
                  PracticeArea(rawValue: name) != nil && value.hands >= 0 &&
                      value.hands <= Int.max / 16 && (0...value.hands).contains(value.successes)
              }) else { return Self() }
        // Ignore removed questions and choices. Grade surviving answers with
        // the current course key, including any newly accepted alternatives.
        let answers = saved.course.responses
        saved.course = CourseProgress()
        for question in CourseUnit.all.flatMap({ $0.exercises }) {
            if let choice = answers[question.id] { saved.course.record(choice, for: question) }
        }
        return saved
    }

    public func save(to defaults: UserDefaults) {
        if hands == 0 && course.responses.isEmpty && session.answered.isEmpty {
            defaults.removeObject(forKey: Self.key)
        } else if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
