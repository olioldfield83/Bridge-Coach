import Testing
import BridgeCore

@Test func coversAllTopics() {
    #expect(Lesson.samples.map(\.topic) == Lesson.Topic.allCases)
    #expect(Lesson.samples.compactMap { $0.choices.first(where: { $0.recommended })?.text }
            == ["1NT", "K♠", "Q♥"])
}

@Test(arguments: Lesson.samples)
func validExercise(_ lesson: Lesson) {
    #expect(lesson.holding.count == 4)
    #expect(lesson.holding.joined().count == 13)
    for suit in lesson.holding {
        #expect(Set(suit).count == suit.count)
        #expect(suit.allSatisfy { "AKQJT98765432".contains($0) })
    }
    #expect(lesson.choices.filter { $0.recommended }.count == 1)
    #expect(lesson.choices.allSatisfy { !$0.explanation.isEmpty })
}

@Test(arguments: Lesson.samples)
func answersAreLockedUntilRetry(_ lesson: Lesson) {
    var attempt = Attempt(lesson)
    attempt.select(-1)
    attempt.select(lesson.choices.count)
    #expect(attempt.answer == nil)
    attempt.select(0)
    attempt.select(1)
    #expect(attempt.answer?.text == lesson.choices[0].text)
    #expect(Attempt(lesson).answer == nil)
}
