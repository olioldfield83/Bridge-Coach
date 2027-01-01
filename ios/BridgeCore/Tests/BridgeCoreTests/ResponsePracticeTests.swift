import BridgeCore
import Testing

private func checkResponse(_ opening: OpeningBid, _ cards: String, _ points: Int,
                           _ expected: ResponseBid) throws {
    let hand = try holding(cards)
    let result = try #require(ResponseAdvice(opening: opening, hand: hand))
    #expect(result.evaluation.highCardPoints == points)
    #expect(result.recommended == expected)
    #expect(ResponseBid.choices(over: opening).contains(expected))
    #expect(result.feedback(for: expected) == result.explanation)
}

@Test func naturalNoTrumpInvitationsAndGame() throws {
    try checkResponse(.oneNT, "KQ7 A83 J95 8742", 10, .pass)
    try checkResponse(.oneNT, "KQ7 A83 Q95 8742", 11, .noTrump(2))
    try checkResponse(.oneNT, "KQ7 A83 K95 8742", 12, .noTrump(2))
    try checkResponse(.oneNT, "KQ7 A83 K95 J742", 13, .noTrump(3))
}

@Test func staymanAndNaturalTakeoutsWithoutTransfers() throws {
    try checkResponse(.oneNT, "KQ74 A83 J95 872", 10, .pass)
    try checkResponse(.oneNT, "KQ74 A83 Q95 872", 11, .suit(2, .clubs))
    try checkResponse(.oneNT, "KQ7 A843 K95 J72", 13, .suit(2, .clubs))
    try checkResponse(.oneNT, "KQ742 83 952 872", 5, .suit(2, .spades))
    try checkResponse(.oneNT, "83 KQ742 952 872", 5, .suit(2, .hearts))
    try checkResponse(.oneNT, "83 742 KQ9752 82", 5, .suit(2, .diamonds))
    try checkResponse(.oneNT, "KQ742 A83 K95 J2", 13, .suit(3, .spades))
    try checkResponse(.oneNT, "A83 KQ9742 K5 J2", 13, .suit(4, .hearts))
}

@Test func responderRaiseBoundaries() throws {
    try checkResponse(.one(.spades), "KQ74 983 952 872", 5, .pass)
    try checkResponse(.one(.spades), "KQ74 J83 952 872", 6, .suit(2, .spades))
    try checkResponse(.one(.spades), "KQ74 A83 952 872", 9, .suit(2, .spades))
    try checkResponse(.one(.spades), "KQ74 A83 J52 872", 10, .suit(3, .spades))
    try checkResponse(.one(.spades), "KQ74 A83 K52 872", 12, .suit(3, .spades))
    try checkResponse(.one(.hearts), "A83 KQ74 K52 J72", 13, .suit(4, .hearts))
    try checkResponse(.one(.diamonds), "A83 742 KQ52 872", 9, .suit(2, .diamonds))
}

@Test func newSuitLengthAndStrength() throws {
    try checkResponse(.one(.diamonds), "K974 QJ83 952 87", 6, .suit(1, .hearts))
    try checkResponse(.one(.hearts), "K974 83 A952 Q87", 9, .suit(1, .spades))
    try checkResponse(.one(.spades), "974 A83 KQ52 872", 9, .noTrump(1))
    try checkResponse(.one(.spades), "974 A83 KQ52 J72", 10, .suit(2, .diamonds))
    try checkResponse(.one(.spades), "97 A853 KQ52 J72", 10, .suit(2, .diamonds))
    try checkResponse(.one(.spades), "97 A8543 KQ52 J7", 10, .suit(2, .hearts))
    try checkResponse(.one(.clubs), "KQ742 A8543 92 J", 10, .suit(1, .spades))
}

@Test func responsesToStrongAndWeakTwoOpenings() throws {
    try checkResponse(.two(.clubs), "974 853 952 8742", 0, .suit(2, .diamonds))
    try checkResponse(.two(.hearts), "K974 83 952 8742", 3, .pass)
    try checkResponse(.two(.spades), "974 853 952 8742", 0, .suit(3, .spades))
    try checkResponse(.two(.diamonds), "974 853 K952 874", 3, .suit(4, .diamonds))
    try checkResponse(.twoNT, "974 853 Q52 8742", 2, .pass)
    try checkResponse(.twoNT, "974 853 KQ2 8742", 5, .noTrump(3))
    try checkResponse(.twoNT, "9742 853 KQ2 874", 5, .suit(3, .clubs))
}

@Test func skipUnsupportedAuctions() throws {
    let hand = try holding("KQ742 A83 Q95 72")
    #expect(ResponseAdvice(opening: .oneNT, hand: hand) == nil)
    #expect(ResponseAdvice(opening: .pass, hand: hand) == nil)
    #expect(ResponsePractice(deal: Deck().deal(dealer: .south)) == nil)
}

@Test func responseChoicesAlwaysOutrankOpening() {
    let order = OpeningBid.choices.dropFirst().map(\.title)
    for (index, opening) in OpeningBid.choices.dropFirst().enumerated() {
        let choices = ResponseBid.choices(over: opening)
        #expect(choices.contains(.pass))
        #expect(Set(choices).count == choices.count)
        #expect(Set(choices.map(\.title)).isDisjoint(with: order.prefix(index + 1)))
    }
}

@Test func generatedResponsesMatchTheAuctionAndLockUntilRetry() {
    for _ in 0..<200 {
        var round = ResponsePractice.deal()
        let hand = round.hand
        let opening = round.advice.opening
        let choices = ResponseBid.choices(over: opening)
        #expect(choices.contains(round.advice.recommended))
        #expect(ResponseAdvice(opening: opening, hand: hand)?.recommended == round.advice.recommended)
        for choice in choices {
            #expect(!round.advice.feedback(for: choice).isEmpty)
        }
        round.choose(.suit(1, .clubs))
        #expect(round.answer == nil)
        round.choose(.pass)
        round.choose(.noTrump(3))
        #expect(round.answer == .pass)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.hand == hand)
        #expect(round.advice.opening == opening)
    }
}

@Test func supportUpgradesNeedShortageTrumpQualityAndPlayingStrength() throws {
    let opening = OpeningBid.one(.spades)
    let cases: [(String, Int, Int?)] = [
        ("KQ74 2 A5432 875", 2, 3),
        ("KQ74 2 AK432 875", 3, 4),
        ("KQ74 A83 952 872", 2, nil),  // Flat
        ("8742 2 AK432 Q75", 2, nil),   // No trump honours
        ("KJ74 Q J5432 J75", 2, nil)    // Nine basic losers
    ]
    for (cards, base, upgrade) in cases {
        let hand = try holding(cards)
        let advice = try #require(ResponseAdvice(opening: opening, hand: hand))
        #expect(advice.recommended == .suit(base, .spades))
        let expected = upgrade.map { ResponseBid.suit($0, .spades) }
        #expect(advice.alternative == expected)
        if let expected {
            #expect(ResponseBid.choices(over: opening).contains(expected))
            #expect(advice.feedback(for: expected).contains("credit"))
        }
    }
}
