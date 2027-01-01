import BridgeCore
import Testing

@discardableResult
private func checkCall(_ cards: String, _ points: Int, _ auction: CompetitiveAuction,
                       _ expected: ResponseBid, _ risk: Vulnerability = .neither) throws -> CompetitiveAdvice {
    let hand = try holding(cards)
    #expect(HandEvaluation(hand).highCardPoints == points)
    let result = try #require(CompetitiveAdvice(hand: hand, auction: auction, vulnerability: risk))
    #expect(result.recommended == expected)
    #expect(result.choices.contains(expected))
    #expect(result.feedback(for: expected) == result.explanation)
    return result
}

@Test func overcallStrengthTracksOurVulnerability() throws {
    let hand = "KQ874 K83 952 72"
    for risk in [Vulnerability.neither, .eastWest] {
        try checkCall(hand, 8, .direct(.hearts), .suit(1, .spades), risk)
    }
    for risk in [Vulnerability.northSouth, .both] {
        let result = try checkCall(hand, 8, .direct(.hearts), .pass, risk)
        #expect(result.alternative == .suit(1, .spades))
    }
    try checkCall("KQ874 K83 J52 72", 9, .direct(.hearts), .suit(1, .spades), .both)
}

@Test func suitQualityAndTwoLevelThreshold() throws {
    try checkCall("98754 KQ3 K52 72", 8, .direct(.clubs), .pass)
    try checkCall("K87 KQ543 J52 72", 9, .direct(.spades), .pass)
    try checkCall("K87 KQ543 Q52 72", 10, .direct(.spades), .suit(2, .hearts))
    try checkCall("K87 KQ543 Q52 72", 10, .direct(.spades), .pass, .northSouth)
    try checkCall("K87 KQ543 K52 72", 11, .direct(.spades), .suit(2, .hearts), .northSouth)
    try checkCall("K87 KJ543 K52 72", 10, .direct(.spades), .pass)
}

@Test func weakJumpOvercallsNeedExtraLengthAndQuality() throws {
    try checkCall("AQ9842 873 52 72", 6, .direct(.hearts), .suit(2, .spades))
    try checkCall("AQ9842 873 52 72", 6, .direct(.hearts), .pass, .both)
    try checkCall("AQ9842 Q73 52 72", 8, .direct(.hearts), .pass, .both)
    try checkCall("AQ9842 K73 52 72", 9, .direct(.hearts), .suit(1, .spades), .both)
    try checkCall("AKJ842 873 52 72", 8, .direct(.hearts), .suit(2, .spades), .both)
    try checkCall("873 AQ9842 52 72", 6, .direct(.spades), .pass)
    try checkCall("83 AQ98432 52 72", 6, .direct(.spades), .suit(3, .hearts))
    try checkCall("83 AQ98432 52 72", 6, .direct(.spades), .pass, .northSouth)
}

@Test func directNoTrumpNeedsStrengthShapeAndProtection() throws {
    try checkCall("KQ74 A83 K95 A72", 16, .direct(.hearts), .noTrump(1))
    try checkCall("AKQ7 K83 K95 K72", 18, .direct(.hearts), .noTrump(1))
    try checkCall("AKQ7 Q83 K95 K72", 17, .direct(.hearts), .noTrump(1))
    try checkCall("AKQ7 J843 K95 K2", 16, .direct(.hearts), .noTrump(1))
    for cards in ["KQ74 A83 K95 K72", "AKQ7 843 K95 A72", "AKQ7 A83 K95 K72", "AKQ7 Q8 K954 K72"] {
        let hand = try holding(cards)
        #expect(CompetitiveAdvice(hand: hand, auction: .direct(.hearts), vulnerability: .neither) == nil)
    }
    let noStop = try checkCall("KQ874 832 K52 72", 8, .direct(.hearts), .suit(1, .spades))
    #expect(noStop.feedback(for: .noTrump(1)).contains("lack a guard"))
    try checkCall("KQ8742 K3 K52 A2", 15, .direct(.hearts), .suit(1, .spades))
}

@Test func respondWhenOpponentsIntervene() throws {
    let auction = CompetitiveAuction.interference(opening: .hearts, overcall: .spades)
    try checkCall("872 KQ43 K52 872", 8, auction, .suit(2, .hearts))
    try checkCall("Q72 843 K52 K872", 8, auction, .noTrump(1))
    try checkCall("872 843 952 K872", 3, auction, .pass)
    try checkCall("KQ872 843 J52 72", 6, .interference(opening: .diamonds, overcall: .hearts), .suit(1, .spades))
}

@Test func supportAnOvercallOrCueBidWithGameInterest() throws {
    let auction = CompetitiveAuction.advance(opening: .diamonds, overcall: .spades)
    try checkCall("K72 843 K52 9872", 6, auction, .suit(2, .spades))
    try checkCall("K72 843 K52 K872", 9, auction, .suit(2, .spades))
    try checkCall("K72 J43 K52 K872", 10, auction, .suit(2, .diamonds))
    try checkCall("72 9843 K52 AQ72", 9, auction, .noTrump(1))
    try checkCall("72 9843 K52 9872", 3, auction, .pass)
}

@Test func filterOutDoublesAndImpossibleAuctions() throws {
    let hand = try holding("AK74 Q853 K952 7")
    for auction in [CompetitiveAuction.direct(.clubs),
                    .interference(opening: .hearts, overcall: .diamonds),
                    .advance(opening: .spades, overcall: .spades)] {
        #expect(CompetitiveAdvice(hand: hand, auction: auction, vulnerability: .neither) == nil)
    }
    #expect(CompetitivePractice(deal: Deck().deal(dealer: .south), vulnerability: .both) == nil)
}

@Test func competitiveRoundUsesOnlyVisibleInformationAndLocksAnswer() throws {
    for _ in 0..<50 {
        var round = CompetitivePractice.deal()
        let advice = round.advice
        let replay = try #require(CompetitiveAdvice(hand: round.hand, auction: advice.auction,
                                                   vulnerability: advice.vulnerability))
        #expect(replay.recommended == advice.recommended)
        #expect(advice.choices.contains(advice.recommended))
        let last = ResponseBid.suit(1, advice.auction.lastSuit)
        round.choose(last)
        #expect(round.answer == nil)
        round.choose(.pass)
        round.choose(.noTrump(1))
        #expect(round.answer == .pass)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.advice.auction == advice.auction)
        #expect(round.advice.vulnerability == advice.vulnerability)
    }
}

@Test func closeOvercallsDependOnVulnerabilityAndSuitQuality() throws {
    let favourable = try checkCall("T4 AKJT3 983 J54", 9, .direct(.spades), .pass, .eastWest)
    #expect(favourable.alternative == .suit(2, .hearts))
    let neutral = try checkCall("T4 AKJT3 983 J54", 9, .direct(.spades), .pass, .neither)
    #expect(neutral.alternative == nil)
    let weaker = try checkCall("K87 KQ543 J52 72", 9, .direct(.spades), .pass, .eastWest)
    #expect(weaker.alternative == nil)
    let minimum = try checkCall("K64 J9 QT5 KQ954", 11, .direct(.hearts), .suit(2, .clubs), .both)
    #expect(minimum.alternative == .pass)
    let long = try checkCall("KQ9852 42 Q43 65", 7, .direct(.hearts), .pass, .both)
    #expect(long.alternative == .suit(1, .spades))
}
