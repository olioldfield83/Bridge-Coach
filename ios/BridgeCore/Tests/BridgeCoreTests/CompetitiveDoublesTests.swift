@testable import BridgeCore
import Testing

private func decision(_ cards: String, _ auction: TakeoutAuction,
                      _ risk: Vulnerability = .neither) throws -> TakeoutAdvice {
    let hand = try holding(cards)
    return try #require(TakeoutAdvice(hand: hand, auction: auction, vulnerability: risk))
}

@Test func protectiveSeatChangesPointsAndVulnerabilityJudgement() throws {
    let light = try decision("KJ72 4 Q762 K953", .balancing(.hearts))
    #expect(light.recommended == .double)
    #expect(light.alternative == nil)
    let vulnerable = try decision("KJ72 4 Q762 K953", .balancing(.hearts), .northSouth)
    #expect(vulnerable.alternative == .pass)
    let direct = try decision("KJ72 4 Q762 K953", .direct(.hearts))
    #expect(direct.recommended == .pass)
    let protective = try decision("KJ7 A62 AQ4 Q872", .balancing(.diamonds))
    let strong = try decision("KJ7 A62 AQ4 Q872", .direct(.diamonds))
    #expect(protective.recommended == .double)
    #expect(strong.recommended == .bid(.noTrump(1)))
}

@Test func conversionNeedsRealTrumpTricks() throws {
    let auction = TakeoutAuction.afterPartnerDouble(.hearts)
    let defend = try decision("A73 AKQJ2 864 75", auction)
    #expect(defend.recommended == .pass)
    #expect(!defend.choices.contains(.double))
    let escape = try decision("KQ73 98642 84 75", auction)
    #expect(escape.recommended == .bid(.suit(1, .spades)))
    #expect(escape.feedback(for: .pass).contains("Five low"))
    let unclear = try holding("K73 KJT62 864 75")
    #expect(TakeoutAdvice(hand: unclear, auction: auction, vulnerability: .both) == nil)
}

@Test func interferenceReleasesAnOtherwiseForcedResponse() throws {
    let weak = "J864 932 Q852 72"
    let forced = try decision(weak, .afterPartnerDouble(.clubs))
    let free = try decision(weak, .interference(opening: .clubs, east: .bid(1, .hearts)))
    #expect(forced.recommended == .bid(.suit(1, .spades)))
    #expect(free.recommended == .pass)
    #expect(!free.choices.contains(.bid(.suit(1, .diamonds))))
    #expect(free.feedback(for: .double).contains("free to pass"))
    let weakHand = try holding(weak)
    for east in [AuctionCall.pass, .double, .bid(1, .clubs), .bid(3, .clubs), .bid(2, nil)] {
        let auction = TakeoutAuction.interference(opening: .clubs, east: east)
        #expect(TakeoutAdvice(hand: weakHand, auction: auction, vulnerability: .neither) == nil)
    }
}

@Test func responsiveDoubleRequiresARaiseInOurAgreement() throws {
    let holdingText = "KJ72 A853 943 72"
    let raised = try decision(holdingText, .interference(opening: .clubs, east: .bid(2, .clubs)))
    #expect(raised.recommended == .double)
    let hand = try holding(holdingText)
    let changed = TakeoutAuction.interference(opening: .clubs, east: .bid(1, .diamonds))
    #expect(TakeoutAdvice(hand: hand, auction: changed, vulnerability: .both) == nil)
}

@Test func competitivePatternsKeepTheirMeaningAndLegalCalls() throws {
    let groups: [([TakeoutScenario], [String])] = [
        (TakeoutScenario.balancing, ["X", "X", "X", "Pass", "Pass", "1NT", "1NT", "X"]),
        (TakeoutScenario.penalties, ["Pass", "Pass", "Pass", "Pass", "1♠", "2♥", "2♣", "1♥"]),
        (TakeoutScenario.interference, ["X", "X", "X", "X", "Pass", "Pass", "2♥", "1♠", "2♠", "Pass", "2♠", "2♥", "1♠"])
    ]
    for (pool, keys) in groups {
        #expect(pool.count == keys.count)
        for (example, expected) in zip(pool, keys) {
            let calls: [AuctionCall]
            switch example.auction {
            case .balancing(let suit): calls = [.bid(1, suit), .pass, .pass]
            case .afterPartnerDouble(let suit): calls = [.bid(1, suit), .double, .pass]
            case .interference(let suit, let east): calls = [.bid(1, suit), .double, east]
            default: Issue.record("Unexpected position"); continue
            }
            var auction = Auction(dealer: .west)
            for call in calls {
                let seat = try #require(auction.turn)
                let accepted = auction.make(call, by: seat)
                #expect(accepted)
            }
            #expect(auction.turn == .south)
            for risk in Vulnerability.allCases {
                let round = try #require(example.round(risk: risk))
                let advice = round.advice
                #expect(advice.recommended.title == expected)
                #expect(advice.choices.contains(advice.recommended))
                if let other = advice.alternative { #expect(advice.choices.contains(other)) }
                for choice in advice.choices {
                    let call: AuctionCall
                    switch choice {
                    case .bid(let bid): call = AuctionCall(bid)
                    case .double: call = .double
                    }
                    #expect(auction.legalCalls.contains(call))
                }
            }
        }
    }
}
