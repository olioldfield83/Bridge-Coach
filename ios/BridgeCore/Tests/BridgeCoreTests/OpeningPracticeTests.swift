import BridgeCore
import Testing

// Original holdings in spade, heart, diamond, club order.
func holding(_ text: String) throws -> Hand {
    let groups = text.split(separator: " ")
    try #require(groups.count == 4)
    var cards: [Card] = []
    for (suit, symbols) in zip(Suit.allCases, groups) {
        for symbol in symbols {
            let rank = try #require(Rank.allCases.first { $0.symbol == String(symbol) })
            cards.append(Card(suit, rank))
        }
    }
    return try #require(Hand(cards: cards))
}

private func advice(_ text: String) throws -> OpeningAdvice {
    let hand = try holding(text)
    return try #require(OpeningAdvice(hand))
}

@Test func balancedOpeningBoundaries() throws {
    let cases: [(String, Int, OpeningBid)] = [
        ("KQ74 A83 Q95 872", 11, .pass),
        ("KQ74 A83 K95 872", 12, .oneNT),
        ("KQ74 A83 K95 Q72", 14, .oneNT),
        ("KQ74 A83 K95 K72", 15, .one(.spades)),
        ("AKQ7 A83 K95 K72", 19, .one(.spades)),
        ("AKQ7 AJ3 K95 K72", 20, .twoNT),
        ("AKQ7 AJ3 KQ5 K72", 22, .twoNT),
        ("AKQ7 AJ3 KQ5 A72", 23, .two(.clubs))
    ]
    for (text, points, bid) in cases {
        let result = try advice(text)
        #expect(result.evaluation.highCardPoints == points)
        #expect(result.recommended == bid)
    }
}

@Test func fiveCardMajorsAndMinors() throws {
    let strongMajor = try advice("AQ872 K43 K52 74")
    #expect(strongMajor.recommended == .one(.spades))
    #expect(strongMajor.alternative == .oneNT)
    let poorMajor = try advice("AQ7 98752 K52 K4")
    #expect(poorMajor.recommended == .oneNT)
    #expect(poorMajor.alternative == .one(.hearts))
    #expect(try advice("AQ7 K43 K8752 74").recommended == .oneNT)
    #expect(try advice("AQ7 K4 K52 98752").recommended == .oneNT)
}

@Test func equalLengthsAndSingletons() throws {
    let cases: [(String, Suit)] = [
        ("AQ72 KQ84 A52 74", .hearts),
        ("AQ872 K9842 K5 7", .spades),
        ("7 KQ84 A752 K942", .diamonds),
        ("KQ84 7 A752 K942", .diamonds),
        ("KQ84 A752 7 K942", .clubs),
        ("KQ84 A752 K942 7", .hearts),
        ("KQ8 A7 K942 K752", .diamonds)
    ]
    for (text, suit) in cases {
        #expect(try advice(text).recommended == .one(suit))
    }
}

@Test func ruleOfTwentyConsidersHonourLocation() throws {
    let below = try advice("AQ875 KJ42 52 74")
    #expect(below.evaluation.ruleOf20 == 19)
    #expect(below.recommended == .pass)
    let sound = try advice("AQ875 KQ42 52 74")
    #expect(sound.evaluation.ruleOf20 == 20)
    #expect(sound.recommended == .one(.spades))
    #expect(sound.alternative == .pass)
    let scattered = try advice("J9875 8742 AK K4")
    #expect(scattered.evaluation.ruleOf20 == 20)
    #expect(scattered.recommended == .pass)
    #expect(scattered.alternative == .one(.spades))
    #expect(try advice("AQ8754 KJ42 52 7").recommended == .one(.spades))
}

@Test func weakTwosAreDistinctFromStrongClubs() throws {
    #expect(try advice("KQ8754 843 52 74").recommended == .two(.spades))
    #expect(try advice("K83 AQ8754 52 74").recommended == .two(.hearts))
    #expect(try advice("843 52 AK8754 74").recommended == .two(.diamonds))
    #expect(try advice("A83 52 K7 KQ8754").recommended == .one(.clubs))
    for text in ["843 52 74 AK8754", "A83 52 987654 J4", "AK98754 82 52 74", "AK8754 9843 52 7"] {
        let hand = try holding(text)
        #expect(OpeningAdvice(hand) == nil)
    }
}

@Test func retryPreservesHandAndLocksFirstAnswer() throws {
    let hand = try holding("KQ74 A83 K95 872")
    var round = try #require(OpeningPractice(hand))
    round.choose(.one(.clubs))
    round.choose(.oneNT)
    #expect(round.answer == .one(.clubs))
    #expect(round.advice.feedback(for: .one(.clubs)).contains("You hold 3"))
    round.retry()
    #expect(round.hand == hand)
    #expect(round.answer == nil)
    round.choose(.oneNT)
    #expect(round.answer == round.advice.recommended)
}

@Test func everyGeneratedExerciseCanBeAnswered() {
    #expect(Set(OpeningBid.choices).count == 11)
    for _ in 0..<250 {
        let round = OpeningPractice.deal()
        #expect(round.answer == nil)
        #expect(OpeningBid.choices.contains(round.advice.recommended))
        #expect(round.advice.evaluation == HandEvaluation(round.hand))
        for bid in OpeningBid.choices {
            #expect(!round.advice.feedback(for: bid).isEmpty)
            #expect(!bid.spoken.isEmpty)
        }
    }
}

@Test func orderedDeckFallbackIsSupported() {
    let hand = Deck().deal(dealer: .south)[.south]
    #expect(OpeningPractice(hand) != nil)
}

@Test func skipVeryStrongDistributionalHands() throws {
    let hand = try holding("AKQJT9 AKQ2 52 7")
    #expect(OpeningAdvice(hand) == nil)
}

@Test func ruleOfTwentyDiscountsABareQueenWithoutChangingPoints() throws {
    let bare = try advice("AQ875 K942 652 Q")
    let working = try advice("AQ875 KQ42 652 4")
    for result in [bare, working] {
        #expect(result.evaluation.highCardPoints == 11)
        #expect(result.evaluation.ruleOf20 == 20)
    }
    #expect(bare.recommended == .pass)
    #expect(bare.alternative == .one(.spades))
    #expect(working.recommended == .one(.spades))
    #expect(working.alternative == .pass)
}
