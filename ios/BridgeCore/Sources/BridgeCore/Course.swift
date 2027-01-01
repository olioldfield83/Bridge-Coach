public struct CourseExercise: Identifiable, Sendable {
    public let id: String
    public let holding: [String]
    public let question: String
    public let choices: [String]
    public let answer: String
    public let explanation: String
    public let alternative: String?

    public func accepts(_ choice: String) -> Bool {
        choice == answer || choice == alternative
    }

    init(_ id: String, _ cards: String, _ question: String, _ choices: [String],
         _ answer: String, _ explanation: String, alternative: String? = nil) {
        self.id = id
        holding = cards.split(separator: " ").map(String.init)
        self.question = question
        self.choices = choices
        self.answer = answer
        self.alternative = alternative
        self.explanation = explanation
    }
}

public struct CourseUnit: Identifiable, Sendable {
    public let id: Int
    public let title: String
    public let guide: String
    public let exercises: [CourseExercise]

    public static let exercisesCount = all.reduce(0) { $0 + $1.exercises.count }
}

/// Each window keeps one latest result per question. Retrying never adds to the total.
public struct CourseProgress: Sendable {
    public private(set) var responses: [String: String] = [:]

    public init() {}

    public func needsReview(_ question: CourseExercise) -> Bool {
        guard let response = responses[question.id] else { return false }
        return !question.accepts(response)
    }

    public var missed: [CourseExercise] {
        CourseUnit.all.flatMap(\.exercises).filter { needsReview($0) }
    }

    public func answered(in unit: CourseUnit) -> Int {
        unit.exercises.filter { responses[$0.id] != nil }.count
    }

    public mutating func record(_ response: String, for question: CourseExercise) {
        guard question.choices.contains(response) else { return }
        responses[question.id] = response
    }
}
