/// A fixed plan for one session. Recalculate only between sessions so that
/// recording a result cannot change the hand a learner is reviewing.
public struct PracticePlan: Sendable {
    public enum Basis: Sendable, Equatable {
        case accuracy, missedLessons, mixed
    }

    public static let topics: [PracticeArea] = [.opening, .response, .rebid, .competition, .takeout, .lead]
    public let basis: Basis
    public let focus: [PracticeArea]
    public let hands: [PracticeArea]

    public init(progress: LearningProgress) {
        let priorities: [PracticeArea]
        if let comparison = progress.comparison {
            priorities = comparison.practise
            basis = .accuracy
        } else {
            let missed = Set(progress.course.missed.map { $0.id })
            var topics = Set<PracticeArea>()
            for unit in CourseUnit.all where unit.exercises.contains(where: { missed.contains($0.id) }) {
                switch unit.id {
                case 3: topics.insert(.opening)
                case 4, 5: topics.insert(.response)
                case 6: topics.insert(.rebid)
                case 7: topics.insert(.competition)
                case 8, 9: topics.insert(.takeout)
                case 11: topics.insert(.lead)
                default: break
                }
            }
            priorities = Self.topics.filter { topics.contains($0) }
            basis = priorities.isEmpty ? .mixed : .missedLessons
        }

        // Stable sort rotates spare places towards less practised topics,
        // including when several topics share the same lowest accuracy.
        let ordered = Self.topics.sorted { progress.stats($0).hands < progress.stats($1).hands }
        let targets = ordered.filter { priorities.contains($0) }
        focus = targets
        guard !targets.isEmpty else {
            hands = ordered
            return
        }
        let others = ordered.filter { !targets.contains($0) }
        let variety = min(2, others.count)
        var plan: [PracticeArea] = []
        var targetIndex = 0
        for index in 0..<Self.topics.count {
            if index == 2 && variety == 2 {
                plan.append(others[0])
            } else if index == 5 && variety > 0 {
                plan.append(others[variety - 1])
            } else {
                plan.append(targets[targetIndex % targets.count])
                targetIndex += 1
            }
        }
        hands = plan
    }
}

public struct PersonalisedSession: Sendable {
    public let plan: PracticePlan
    public private(set) var index = 0
    public private(set) var results: [PracticeResult] = []

    public init(plan: PracticePlan) { self.plan = plan }

    public var current: PracticeArea? {
        plan.hands.indices.contains(index) ? plan.hands[index] : nil
    }

    public var correct: Int { results.filter { $0.success }.count }

    /// Match the position too, since consecutive hands may have the same topic.
    @discardableResult
    public mutating func record(_ result: PracticeResult, at position: Int) -> Bool {
        guard index == position, results.count == index, current == result.area else { return false }
        results.append(result)
        return true
    }

    public mutating func advance(from position: Int) {
        guard position == index, results.count > index else { return }
        index += 1
    }
}
