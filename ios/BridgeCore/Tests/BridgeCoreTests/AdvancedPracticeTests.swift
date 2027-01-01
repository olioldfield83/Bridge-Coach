import BridgeCore
import Testing

@Test func advancedKeysAgreeWithIndependentHandEvaluation() throws {
    let questions = CourseUnit.all.filter { $0.id >= 13 }.flatMap { $0.exercises }
    #expect(questions.count == 40)
    for item in questions {
        let position = try #require(AdvancedPosition.allCases.first { $0.prompt == item.question })
        let hand = try holding(item.holding.joined(separator: " "))
        let round = try #require(AdvancedPractice(hand: hand, position: position))
        let key = round.recommended == .double ? "Double" : round.recommended.title
        #expect(key == item.answer, "Exercise \(item.id)")
        #expect(item.explanation.hasPrefix("\(HandEvaluation(hand).highCardPoints) HCP."))
        let offered = round.choices.map { $0 == .double ? "Double" : $0.title }
        #expect(Set(item.choices).isSubset(of: Set(offered)))
    }
}

@Test func staymanHandlesBothMajorsAndUnresolvedSpades() throws {
    let both = try holding("AK73 Q862 J74 A3")
    #expect(AdvancedPractice(hand: both, position: .showHearts)?.recommended == .bid(.suit(4, .hearts)))
    #expect(AdvancedPractice(hand: both, position: .showSpades)?.recommended == .bid(.suit(4, .spades)))
    #expect(AdvancedPractice(hand: both, position: .denyMajors)?.recommended == .bid(.noTrump(3)))
    let spadesOnly = try holding("AK73 Q86 J742 A3")
    #expect(AdvancedPractice(hand: spadesOnly, position: .showHearts) == nil)
}

@Test func negativeDoubleDependsOnLengthAndInterference() throws {
    let four = try holding("K872 93 QT43 A85")
    let five = try holding("K8752 93 QT4 A85")
    #expect(AdvancedPractice(hand: four, position: .overHeart) == nil) // Four diamonds also support partner
    #expect(AdvancedPractice(hand: five, position: .overHeart)?.recommended == .bid(.suit(1, .spades)))
    let hearts = try holding("93 K872 QT43 A85")
    #expect(AdvancedPractice(hand: hearts, position: .overSpade)?.recommended == .double)
}

@Test func romanKeyCard1430CountsTheTrumpKingAndShowsTheQueen() throws {
    let examples: [(String, Suit)] = [
        ("Q832 K74 K62 J83", .diamonds),
        ("K832 K74 K62 J83", .clubs),
        ("K832 A74 K62 J83", .hearts),
        ("KQ32 A74 K62 J83", .spades),
        ("KQ32 A74 A62 J83", .diamonds),
        ("A832 A74 A62 A83", .clubs),
        ("AK32 A74 A62 A83", .hearts),
        ("AKQ2 A74 A62 A83", .spades)
    ]
    for (cards, suit) in examples {
        let hand = try holding(cards)
        #expect(AdvancedPractice(hand: hand, position: .keyCards)?.recommended == .bid(.suit(5, suit)))
    }
}

@Test func specificKingsSkipTrumpsAndShowTheCheapestSideKing() throws {
    let none = try holding("KQ32 A74 A62 J83")
    let two = try holding("KQ32 K74 K62 J83")
    #expect(AdvancedPractice(hand: none, position: .sideKings)?.recommended == .bid(.suit(6, .spades)))
    #expect(AdvancedPractice(hand: two, position: .sideKings)?.recommended == .bid(.suit(6, .diamonds)))
}

@Test func directFourNoTrumpRemainsQuantitative() throws {
    let minimum = try holding("KQ83 A74 K62 983")
    #expect(AdvancedPractice(hand: minimum, position: .quantitative)?.recommended == .pass)
    let middle = try holding("KQ83 A74 K62 J83")
    #expect(AdvancedPractice(hand: middle, position: .quantitative) == nil)
}

@Test func advancedRoundsOfferTheirAnswerAndLockUntilRetry() throws {
    let fallback = Deck().deal(dealer: .east)[.south]
    #expect(AdvancedPractice(hand: fallback, position: .keyCards)?.recommended == .bid(.suit(5, .clubs)))
    for _ in 0..<20 {
        var round = AdvancedPractice.deal()
        let initial = round.hand
        let best = round.recommended
        #expect(round.choices.contains(best))
        #expect(Set(round.choices).count == round.choices.count)
        round.choose(.pass)
        round.choose(best)
        #expect(round.answer == .pass)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.hand == initial)
        round.choose(best)
        #expect(round.answer == best)
    }
}

@Test func advancedTopicsEnterSixHandPlanThroughMissesOrPractice() throws {
    var data = LearningProgress()
    #expect(!PracticePlan(progress: data).hands.contains(.advanced))
    let question = try #require(CourseUnit.all.last?.exercises.first)
    let wrong = try #require(question.choices.first { !question.accepts($0) })
    data.course.record(wrong, for: question)
    #expect(PracticePlan(progress: data).focus == [.advanced])
    data.course.record(question.answer, for: question)
    #expect(!PracticePlan(progress: data).hands.contains(.advanced))
    for topic in PracticePlan.topics {
        for _ in 0..<5 {
            var tracker = HandAttempt()
            if let result = tracker.finish(topic, success: topic == .opening) { data.add(result) }
        }
    }
    let tied = PracticePlan(progress: data)
    #expect(tied.hands.count == 6)
    #expect(Set(tied.hands) == Set(PracticePlan.topics.filter { $0 != .opening }))
}
