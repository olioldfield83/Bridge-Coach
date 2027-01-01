public struct Lesson: Identifiable, Sendable {
    public enum Topic: String, CaseIterable, Codable, Sendable {
        case opening = "Opening bids"
        case lead = "Opening leads"
        case declarer = "Declarer play"
    }

    public struct Choice: Sendable {
        public let text: String
        public let recommended: Bool
        public let explanation: String
    }

    public var id: Topic { topic }
    public let topic: Topic
    public let title: String
    public let situation: String
    /// One holding per suit, in spade, heart, diamond, club order.
    public let holding: [String]
    public let question: String
    public let choices: [Choice]

    public static let samples: [Lesson] = [
        Lesson(
            topic: .opening, title: "Your first bid",
            situation: "You’re South, first to bid. Neither side is vulnerable. You play a 12–14 no trump.",
            holding: ["KQ74", "A83", "K95", "J72"],
            question: "What do you open?",
            choices: [
                Choice(text: "1♠", recommended: false,
                       explanation: "Four spades can be enough to open the suit in Acol. Here a no-trump opening tells partner your shape and point range straight away."),
                Choice(text: "1NT", recommended: true,
                       explanation: "Count 5 points in spades, 4 in hearts, 3 in diamonds and 1 in clubs. That’s 13 points with a balanced 4–3–3–3 shape."),
                Choice(text: "Pass", recommended: false,
                       explanation: "The spade king and queen alone give you 5 points. Add the ace, king and jack in the other suits and you have enough to open.")
            ]),
        Lesson(
            topic: .lead, title: "West on lead",
            situation: "South opens 1NT and North raises to 3NT. You’re West. Your partnership leads the top of an honour sequence.",
            holding: ["KQJ73", "85", "T62", "974"],
            question: "Which spade do you lead?",
            choices: [
                Choice(text: "K♠", recommended: true,
                       explanation: "The king heads a run of three touching honours. You can force out the ace and work towards winning tricks with the remaining spades."),
                Choice(text: "7♠", recommended: false,
                       explanation: "The seven is fourth highest, but the king, queen and jack form a sequence. Leading the top tells partner more about your honours."),
                Choice(text: "3♠", recommended: false,
                       explanation: "A low spade hides the sequence. Start with the highest touching honour to help partner read your lead.")
            ]),
        Lesson(
            topic: .declarer, title: "Plan a finesse",
            situation: "You’re South in 3NT. Dummy holds the ace, queen and five of hearts. You lead the two of hearts and West plays the six.",
            holding: ["AK74", "832", "K95", "A72"],
            question: "To finesse against West’s possible king, which heart do you play from dummy?",
            choices: [
                Choice(text: "A♥", recommended: false,
                       explanation: "West has already played low. Taking the ace now misses the chance to win the queen while the ace still protects it."),
                Choice(text: "Q♥", recommended: true,
                       explanation: "West has already played low. The queen wins if West holds the king. It can lose to East, even when the decision was sound."),
                Choice(text: "5♥", recommended: false,
                       explanation: "West’s six already beats the five. Play an honour to give yourself a chance of winning this trick.")
            ])
    ]
}

public struct Attempt: Sendable {
    public let lesson: Lesson
    public private(set) var answer: Lesson.Choice?

    public init(_ lesson: Lesson) { self.lesson = lesson }

    public mutating func select(_ index: Int) {
        guard answer == nil, lesson.choices.indices.contains(index) else { return }
        answer = lesson.choices[index]
    }
}

/// Starter lesson participation. An answer counts even when it needs review.
public struct PracticeSession: Codable, Sendable {
    public private(set) var answered: Set<Lesson.Topic> = []

    public init() {}

    public var nextLesson: Lesson? {
        Lesson.samples.first { !answered.contains($0.topic) }
    }

    public mutating func record(_ attempt: Attempt) {
        guard attempt.answer != nil else { return }
        answered.insert(attempt.lesson.topic)
    }
}
