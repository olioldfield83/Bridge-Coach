import BridgeCore
import Testing

@discardableResult
private func checkTakeout(_ cards: String, _ points: Int, _ auction: TakeoutAuction,
                          _ expected: TakeoutCall, risk: Vulnerability = .neither) throws -> TakeoutAdvice {
    let hand = try holding(cards)
    #expect(HandEvaluation(hand).highCardPoints == points)
    let advice = try #require(TakeoutAdvice(hand: hand, auction: auction, vulnerability: risk))
    #expect(advice.recommended == expected)
    #expect(advice.choices.contains(expected))
    #expect(advice.feedback(for: expected) == advice.explanation)
    return advice
}

@Test func takeoutRequiresStrengthAndShape() throws {
    let normal = try checkTakeout("AK74 Q853 K952 7", 12, .direct(.clubs), .double)
    try checkTakeout("AK74 Q853 K95 72", 12, .direct(.clubs), .double, risk: .both)
    try checkTakeout("AK74 Q853 K95 72", 12, .direct(.spades), .pass)
    let weak = try checkTakeout("K874 Q853 K952 7", 8, .direct(.clubs), .pass)
    #expect(normal.choices == weak.choices)
    #expect(weak.feedback(for: .double).contains("shortage"))
    #expect(TakeoutCall.double.spoken == "Double")
}

@Test func takeoutOrNaturalOvercall() throws {
    try checkTakeout("KQ874 K83 952 72", 8, .direct(.hearts), .bid(.suit(1, .spades)))
    try checkTakeout("KQ874 K83 952 72", 8, .direct(.hearts), .pass, risk: .northSouth)
    try checkTakeout("KQ74 A83 K95 A72", 16, .direct(.hearts), .bid(.noTrump(1)))
    try checkTakeout("AKQ7 A83 K95 K72", 19, .direct(.hearts), .double)
    try checkTakeout("AKQ742 A83 K9 J2", 17, .direct(.hearts), .double)
    let choice = try checkTakeout("AK874 Q83 K95 72", 12, .direct(.clubs), .bid(.suit(1, .spades)))
    #expect(choice.alternative == .double)
}

@Test func takeoutZeroPointsStillResponds() throws {
    let answer = try checkTakeout("8754 832 952 872", 0, .afterPartnerDouble(.diamonds), .bid(.suit(1, .spades)))
    #expect(!answer.choices.contains(.double))
    #expect(answer.feedback(for: .pass).contains("plays doubled"))
    try checkTakeout("872 832 952 8762", 0, .afterPartnerDouble(.spades), .bid(.suit(2, .clubs)))
}

@Test func takeoutJumpIsRelativeToCheapestLegalSuit() throws {
    try checkTakeout("K874 Q83 K95 872", 8, .afterPartnerDouble(.diamonds), .bid(.suit(1, .spades)))
    try checkTakeout("K874 Q83 K95 J72", 9, .afterPartnerDouble(.diamonds), .bid(.suit(2, .spades)))
    try checkTakeout("Q83 K874 K95 J72", 9, .afterPartnerDouble(.spades), .bid(.suit(3, .hearts)))
    try checkTakeout("K83 A874 K95 Q72", 12, .afterPartnerDouble(.spades), .bid(.suit(3, .hearts)))
}

@Test func takeoutNoTrumpRangesRequireProtection() throws {
    let auction = TakeoutAuction.afterPartnerDouble(.diamonds)
    try checkTakeout("832 872 K952 K72", 6, auction, .bid(.noTrump(1)))
    try checkTakeout("K32 872 K952 K72", 9, auction, .bid(.noTrump(1)))
    try checkTakeout("K32 J72 K952 K72", 10, auction, .bid(.noTrump(2)))
    try checkTakeout("K32 K72 K952 K72", 12, auction, .bid(.noTrump(2)))
    try checkTakeout("A32 K72 K952 K72", 13, auction, .bid(.noTrump(3)))
    try checkTakeout("A32 A72 A952 K72", 15, auction, .bid(.noTrump(3)))
    let unguarded = try holding("K32 K72 9852 K72")
    #expect(TakeoutAdvice(hand: unguarded, auction: auction, vulnerability: .both) == nil)
}

@Test func takeoutMajorPreferenceAndCueBid() throws {
    let auction = TakeoutAuction.afterPartnerDouble(.clubs)
    try checkTakeout("873 K872 Q952 72", 5, auction, .bid(.suit(1, .hearts)))
    let tied = try checkTakeout("K873 K872 952 72", 6, auction, .bid(.suit(1, .spades)))
    #expect(tied.alternative == .bid(.suit(1, .hearts)))
    try checkTakeout("K873 K872 K52 Q2", 11, auction, .bid(.suit(2, .clubs)))
}

@Test func takeoutReplayAndRetry() throws {
    #expect(TakeoutPractice(deal: Deck().deal(dealer: .south), vulnerability: .both) == nil)
    for _ in 0..<30 {
        var round = TakeoutPractice.deal()
        let advice = round.advice
        let replay = try #require(TakeoutAdvice(hand: round.hand, auction: advice.auction,
                                                vulnerability: advice.vulnerability))
        #expect(replay.recommended == advice.recommended)
        #expect(Set(advice.choices).count == advice.choices.count)
        if case .afterPartnerDouble = advice.auction {
            round.choose(.double)
            #expect(round.answer == nil)
        }
        round.choose(advice.recommended)
        round.choose(.pass)
        #expect(round.answer == advice.recommended)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.advice.auction == advice.auction)
        #expect(round.advice.vulnerability == advice.vulnerability)
    }
}
