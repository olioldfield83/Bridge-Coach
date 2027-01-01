import BridgeCore
import Testing

@Test func courseCoverageAndUniqueHands() throws {
    let units = CourseUnit.all
    let questions = units.flatMap(\.exercises)
    #expect(units.count == 12)
    #expect(CourseUnit.exercisesCount == 120)
    #expect(Set(questions.map(\.id)).count == questions.count)
    var hands = Set<Set<Card>>()
    for (index, unit) in units.enumerated() {
        #expect(unit.id == index + 1)
        #expect(!unit.title.isEmpty && !unit.guide.isEmpty)
        #expect(unit.exercises.count == 10)
        for (number, item) in unit.exercises.enumerated() {
            #expect(item.id == "\(unit.id).\(number + 1)")
            #expect(!item.question.isEmpty && !item.explanation.isEmpty)
            #expect(item.choices.count == 3)
            #expect(Set(item.choices).count == 3)
            #expect(item.choices.contains(item.answer))
            if unit.id == 10 {
                #expect(item.holding.isEmpty)
            } else {
                let hand = try holding(item.holding.joined(separator: " "))
                hands.insert(Set(hand.cards))
            }
        }
    }
    #expect(hands.count == 110)
}

@Test func openingLeadChoicesAreHeld() throws {
    let leads = try #require(CourseUnit.all.first { $0.id == 11 })
    for item in leads.exercises {
        let hand = try holding(item.holding.joined(separator: " "))
        for choice in item.choices {
            let suit = try #require(["♠": Suit.spades, "♥": .hearts, "♦": .diamonds, "♣": .clubs][String(choice.suffix(1))])
            let rank = String(choice.dropLast())
            let symbols = hand.ranks(in: suit).map(\.symbol)
            #expect(symbols.contains(rank == "10" ? "T" : rank))
        }
    }
}

@Test func courseProgressCountsOnceAndClearsCorrections() throws {
    let unit = try #require(CourseUnit.all.first)
    let item = try #require(unit.exercises.first)
    var progress = CourseProgress()
    progress.record("Invalid", for: item)
    #expect(progress.responses.isEmpty)
    let wrong = try #require(item.choices.first { $0 != item.answer })
    progress.record(wrong, for: item)
    progress.record(wrong, for: item)
    #expect(progress.answered(in: unit) == 1)
    #expect(progress.missed.map(\.id) == [item.id])
    progress.record(item.answer, for: item)
    #expect(progress.missed.isEmpty)
    #expect(progress.answered(in: unit) == 1)
    for question in CourseUnit.all.flatMap(\.exercises) {
        progress.record(question.answer, for: question)
    }
    #expect(progress.responses.count == CourseUnit.exercisesCount)
    #expect(progress.missed.isEmpty)
    progress = CourseProgress()
    #expect(progress.answered(in: unit) == 0)
}

@Test func additionalAcolChoicesClearCourseReview() throws {
    var progress = CourseProgress()
    let questions = CourseUnit.all.flatMap { $0.exercises }
    for (id, alternative) in [("3.3", "1NT"), ("7.3", "2♥"), ("7.4", "Pass"), ("7.7", "1♠")] {
        let item = try #require(questions.first { $0.id == id })
        #expect(item.choices.contains(alternative))
        #expect(item.accepts(alternative))
        let wrong = try #require(item.choices.first { !item.accepts($0) })
        progress.record(wrong, for: item)
        #expect(progress.needsReview(item))
        progress.record(alternative, for: item)
        #expect(progress.missed.isEmpty)
    }
}
