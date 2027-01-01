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

@Test func takeoutJudgementHands() throws {
    let auction = TakeoutAuction.afterPartnerDouble(.hearts)
    let major = try checkTakeout("KQ52 82 T9 98543", 5, auction, .bid(.suit(1, .spades)))
    #expect(major.alternative == .bid(.suit(2, .clubs)))
    #expect(major.feedback(for: .bid(.suit(2, .clubs))).contains("full credit"))
    let minor = try checkTakeout("8542 82 T9 KQ543", 5, auction, .bid(.suit(2, .clubs)))
    #expect(minor.alternative == .bid(.suit(1, .spades)))
    let jump = try checkTakeout("KQ52 82 AT 98543", 9, auction, .bid(.suit(2, .spades)))
    #expect(jump.alternative == .bid(.suit(3, .clubs)))
    let game = try checkTakeout("KT7543 A52 9 AT3", 11, auction, .bid(.suit(2, .spades)))
    #expect(game.alternative == .bid(.suit(4, .spades)))
    let thin = try holding("AK7 J765 542 A84")
    #expect(TakeoutAdvice(hand: thin, auction: auction, vulnerability: .neither) == nil)
    let noStop = try checkTakeout("J543 872 AJ4 K52", 9, auction, .bid(.suit(2, .spades)))
    #expect(noStop.alternative == nil)
}

@Test func takeoutStrongSuitAndBalancedPriority() throws {
    try checkTakeout("AKQ75 A2 KJ43 82", 17, .direct(.hearts), .double)
    try checkTakeout("AKQ75 A32 KJ4 82", 17, .direct(.hearts), .bid(.noTrump(1)))
}

@Test func courseAndPracticeAgreeOnTakeoutAlternatives() throws {
    let cautious = try checkTakeout("QJ A73 K854 QJ87", 13, .direct(.spades), .double)
    #expect(cautious.alternative == .pass)
    let stopped = try checkTakeout("J543 AK2 J84 752", 9, .afterPartnerDouble(.hearts), .bid(.suit(2, .spades)))
    #expect(stopped.alternative == .bid(.noTrump(1)))
    var progress = CourseProgress()
    for (id, accepted, wrong) in [("8.2", "Pass", "1NT"), ("9.4", "1NT", "1♠")] {
        let questions = CourseUnit.all.flatMap { $0.exercises }
        let item = try #require(questions.first { $0.id == id })
        #expect(item.choices.contains(accepted))
        #expect(item.accepts(item.answer))
        #expect(item.accepts(accepted))
        progress.record(wrong, for: item)
        #expect(progress.needsReview(item))
        progress.record(accepted, for: item)
        #expect(progress.missed.isEmpty)
    }
}

@Test func favourableLightDoubleNeedsTheShapeAndWorkingValues() throws {
    let light = try checkTakeout("KQ74 A853 Q952 7", 11, .direct(.clubs), .pass, risk: .eastWest)
    #expect(light.alternative == .double)
    #expect(light.feedback(for: .double).contains("full credit"))
    let hand = try holding("KQ74 A853 Q952 7")
    let other = TakeoutAdvice(hand: hand, auction: .direct(.clubs), vulnerability: .both)
    #expect(other?.alternative != .double)
}

@Test func gameStrengthAfterPartnerDoubles() throws {
    let auction = TakeoutAuction.afterPartnerDouble(.hearts)
    try checkTakeout("KQ874 83 A95 A72", 13, auction, .bid(.suit(4, .spades)))
    try checkTakeout("KQ74 83 A952 A72", 13, auction, .bid(.suit(2, .hearts)))
    try checkTakeout("K83 A72 A952 Q72", 13, auction, .bid(.noTrump(3)))
}

@Test func rebidDistinguishesForcedAndInvitationalReplies() throws {
    let minimum = TakeoutAuction.rebid(opening: .clubs, reply: .suit(1, .spades))
    let jump = TakeoutAuction.rebid(opening: .clubs, reply: .suit(2, .spades))
    try checkTakeout("KQ74 A853 K95 72", 12, minimum, .pass)
    try checkTakeout("KQ74 A853 K95 72", 12, jump, .pass)
    try checkTakeout("AK74 AQ53 K95 72", 16, minimum, .bid(.suit(2, .spades)))
    let game = try checkTakeout("AK74 AQ53 K95 72", 16, jump, .bid(.suit(4, .spades)))
    #expect(!game.choices.contains(.double))
    #expect(!game.choices.contains(.bid(.suit(2, .spades))))
    #expect(!game.choices.contains(.bid(.noTrump(1))))
}

@Test func rebidUsesTheCheapestLegalLevelAndRecognisesCueBids() throws {
    let first = TakeoutAuction.rebid(opening: .hearts, reply: .suit(1, .spades))
    let second = TakeoutAuction.rebid(opening: .hearts, reply: .suit(2, .clubs))
    let cue = TakeoutAuction.rebid(opening: .hearts, reply: .suit(2, .hearts))
    try checkTakeout("AKQ A83 K954 K72", 19, first, .bid(.noTrump(1)))
    try checkTakeout("AKQ A83 K954 K72", 19, second, .bid(.noTrump(2)))
    try checkTakeout("AKQ742 A83 K9 J2", 17, second, .bid(.suit(2, .spades)))
    try checkTakeout("AK74 72 Q853 K95", 12, cue, .bid(.suit(2, .spades)))
    let hand = try holding("AK74 72 Q853 K95")
    for invalid in [ResponseBid.pass, .suit(1, .diamonds), .suit(3, .hearts)] {
        let auction = TakeoutAuction.rebid(opening: .hearts, reply: invalid)
        #expect(TakeoutAdvice(hand: hand, auction: auction, vulnerability: .neither) == nil)
    }
}

@Test func rebidAfterStoppedNoTrumpResponse() throws {
    let one = TakeoutAuction.rebid(opening: .clubs, reply: .noTrump(1))
    let two = TakeoutAuction.rebid(opening: .clubs, reply: .noTrump(2))
    try checkTakeout("KQ74 A853 K95 72", 12, one, .pass)
    try checkTakeout("AK74 AQ53 K95 72", 16, one, .bid(.noTrump(2)))
    try checkTakeout("AK74 AQ53 K95 72", 16, two, .bid(.noTrump(3)))
}

@Test func targetedTakeoutModesKeepTheirRoleAndLegalChoices() throws {
    for mode in TakeoutPractice.Mode.allCases {
        var round = TakeoutPractice.deal(mode: mode)
        let original = round.advice
        switch (mode, original.auction) {
        case (.mixed, _), (.direct, .direct), (.response, .afterPartnerDouble): break
        case (.balancing, .balancing), (.penalty, .afterPartnerDouble), (.interference, .interference): break
        case (.rebid, .rebid(let opening, let reply)):
            var auction = Auction(dealer: .east)
            for call in [AuctionCall.bid(1, opening), .double, .pass, AuctionCall(reply), .pass] {
                let seat = try #require(auction.turn)
                let accepted = auction.make(call, by: seat)
                #expect(accepted)
            }
            #expect(auction.turn == .south)
            for option in original.choices {
                guard case .bid(let bid) = option else {
                    Issue.record("Unexpected double")
                    continue
                }
                #expect(auction.legalCalls.contains(AuctionCall(bid)))
            }
        default: Issue.record("Wrong takeout role")
        }
        round.choose(original.recommended)
        #expect(round.answer == original.recommended)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.advice.auction == original.auction)
    }
}
