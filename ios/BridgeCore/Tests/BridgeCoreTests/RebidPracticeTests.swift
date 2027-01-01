import BridgeCore
import Testing

@discardableResult
private func rebid(_ text: String, _ points: Int, _ opening: OpeningBid,
                   _ response: ResponseBid, _ expected: ResponseBid) throws -> RebidAdvice {
    let hand = try holding(text)
    #expect(HandEvaluation(hand).highCardPoints == points)
    let result = try #require(RebidAdvice(hand: hand, response: response))
    #expect(result.opening == opening)
    #expect(result.recommended == expected)
    #expect(result.choices.contains(expected))
    #expect(result.feedback(for: expected) == result.explanation)
    return result
}

@Test func noTrumpRebidDependsOnResponseLevel() throws {
    for (text, points, low, high) in [
        ("KQ7 A83 K95 K742", 15, 1, 2),
        ("KQ7 A83 K95 AJ42", 17, 2, 3),
        ("AKQ A83 K95 K742", 19, 3, 3)
    ] {
        let result = try rebid(text, points, .one(.clubs), .suit(1, .hearts), .noTrump(low))
        #expect(result.feedback(for: .pass).contains("forcing"))
        let spades = text.split(separator: " ").map { String($0) }
        let rotated = [spades[3], spades[1], spades[2], spades[0]].joined(separator: " ")
        try rebid(rotated, points, .one(.spades), .suit(2, .diamonds), .noTrump(high))
    }
}

@Test func staymanShowsHeartsFirstAndDeniesWithDiamonds() throws {
    try rebid("KQ74 A832 K95 72", 12, .oneNT, .suit(2, .clubs), .suit(2, .hearts))
    try rebid("KQ74 A83 K95 872", 12, .oneNT, .suit(2, .clubs), .suit(2, .spades))
    try rebid("KQ7 A83 K9 98752", 12, .oneNT, .suit(2, .clubs), .suit(2, .diamonds))
    try rebid("AKQ7 AJ3 K95 K72", 20, .twoNT, .suit(3, .clubs), .suit(3, .spades))
}

@Test func weakNoTrumpInvitationsAndTakeouts() throws {
    try rebid("KQ74 A83 K95 872", 12, .oneNT, .noTrump(2), .pass)
    let middle = try rebid("KQ74 A83 K95 J72", 13, .oneNT, .noTrump(2), .pass)
    #expect(middle.alternative == .noTrump(3))
    try rebid("KQ74 A83 K95 Q72", 14, .oneNT, .noTrump(2), .noTrump(3))
    for suit in [Suit.diamonds, .hearts, .spades] {
        try rebid("KQ74 A83 K95 Q72", 14, .oneNT, .suit(2, suit), .pass)
    }
    try rebid("KQ74 A83 K95 Q72", 14, .oneNT, .suit(3, .hearts), .suit(4, .hearts))
    try rebid("KQ74 A8 K953 Q72", 14, .oneNT, .suit(3, .hearts), .noTrump(3))
}

@Test func raisePartnersMajorBeforeShowingShape() throws {
    try rebid("Q7 KJ83 A9 K9742", 13, .one(.clubs), .suit(1, .hearts), .suit(2, .hearts))
    try rebid("Q7 KJ83 A9 AK742", 17, .one(.clubs), .suit(1, .hearts), .suit(3, .hearts))
    try rebid("KQ974 A83 K95 Q2", 14, .one(.spades), .suit(2, .hearts), .suit(3, .hearts))
    try rebid("KQ974 A83 K95 K2", 15, .one(.spades), .suit(2, .hearts), .suit(4, .hearts))
}

@Test func reverseRequiresStrengthAndDependsOnAvailableSpace() throws {
    let minimum = "K7 AQ83 KJ952 Q2"
    try rebid(minimum, 15, .one(.diamonds), .suit(1, .spades), .suit(2, .diamonds))
    try rebid("KJ AQ83 KJ952 Q2", 16, .one(.diamonds), .suit(1, .spades), .suit(2, .hearts))
    try rebid("AQ83 K7 KJ952 Q2", 15, .one(.diamonds), .suit(1, .hearts), .suit(1, .spades))
    try rebid("K7 KJ952 AQ83 Q2", 15, .one(.hearts), .suit(1, .spades), .suit(2, .diamonds))
}

@Test func repeatLongSuitOrJump() throws {
    try rebid("K7 AQJ832 K95 72", 13, .one(.hearts), .suit(1, .spades), .suit(2, .hearts))
    try rebid("K7 AQJ832 K95 K2", 16, .one(.hearts), .suit(1, .spades), .suit(3, .hearts))
}

@Test func decisionsAfterLimitedResponses() throws {
    let minimum = "KQ74 A83 K95 K72"
    try rebid(minimum, 15, .one(.spades), .noTrump(1), .pass)
    try rebid(minimum, 15, .one(.spades), .suit(2, .spades), .pass)
    try rebid(minimum, 15, .one(.spades), .suit(3, .spades), .suit(4, .spades))
    try rebid("KQ74 A83 K95 AJ2", 17, .one(.spades), .suit(2, .spades), .suit(3, .spades))
    try rebid("AKQ7 A83 K95 K72", 19, .one(.spades), .noTrump(1), .noTrump(3))
    try rebid("K7 Q83 KJ952 A72", 13, .oneNT, .suit(2, .diamonds), .pass)
    try rebid("K7 Q8 KJ952 A742", 13, .one(.diamonds), .suit(2, .diamonds), .pass)
}

@Test func strongClubsAfterWaitingResponse() throws {
    try rebid("AKQ7 AJ3 KQ5 A72", 23, .two(.clubs), .suit(2, .diamonds), .noTrump(2))
    try rebid("AKQ7 AJ3 KQ5 AQ2", 25, .two(.clubs), .suit(2, .diamonds), .noTrump(3))
}

@Test func rejectUnsupportedRebidPositions() throws {
    let hand = try holding("KQ74 A83 K95 K72")
    for response in [ResponseBid.pass, .suit(1, .clubs), .suit(1, .spades), .suit(4, .spades)] {
        #expect(RebidAdvice(hand: hand, response: response) == nil)
    }
    #expect(RebidPractice(deal: Deck().deal(dealer: .north)) == nil)
}

private struct RebidGenerator: RandomNumberGenerator {
    var state: UInt64 = 12

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

@Test func generatedRebidsUseTheActualDealAndLockUntilRetry() throws {
    var generator = RebidGenerator()
    var supported = 0
    for _ in 0..<500 {
        var deck = Deck()
        deck.shuffle(using: &generator)
        let deal = deck.deal(dealer: .south)
        guard var round = RebidPractice(deal: deal) else { continue }
        supported += 1
        let opening = try #require(OpeningAdvice(deal[.south]))
        let response = try #require(ResponseAdvice(opening: opening.recommended, hand: deal[.north]))
        #expect(round.hand == deal[.south])
        #expect(round.advice.opening == opening.recommended)
        #expect(round.advice.response == response.recommended)
        #expect(response.recommended != .pass)
        let choices = round.advice.choices
        #expect(Set(choices).count == choices.count)
        #expect(choices.contains(round.advice.recommended))
        #expect(!choices.contains(response.recommended))
        let ordered = (1...4).flatMap { level in
            Suit.allCases.reversed().map { ResponseBid.suit(level, $0) } + [.noTrump(level)]
        }
        let last = try #require(ordered.firstIndex(of: response.recommended))
        let legal = Set(ordered.dropFirst(last + 1)).union([.pass])
        #expect(Set(choices).isSubset(of: legal))
        round.choose(response.recommended)
        #expect(round.answer == nil)
        round.choose(.pass)
        round.choose(.noTrump(3))
        #expect(round.answer == .pass)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.hand == deal[.south])
        round.choose(round.advice.recommended)
        #expect(round.answer == round.advice.recommended)
    }
    #expect(supported > 0)
}

@Test func threeNoTrumpDescribesTheSameRangeAcrossTwoLevelResponses() throws {
    for (cards, points) in [("KQ7 AJ42 K95 A83", 17), ("KQ7 AQ42 K95 A83", 18), ("KQ7 AK42 K95 A83", 19)] {
        let result = try rebid(cards, points, .one(.hearts), .suit(2, .clubs), .noTrump(3))
        #expect(result.explanation.contains("17–19"))
        let low = try rebid(cards, points, .one(.hearts), .suit(1, .spades), .noTrump(points == 19 ? 3 : 2))
        #expect(!low.explanation.contains("17–19"))
    }
}
