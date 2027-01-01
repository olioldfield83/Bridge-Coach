@testable import BridgeCore
import Testing

private func playAuction(_ calls: [AuctionCall], dealer: Seat = .south) throws -> Auction {
    var auction = Auction(dealer: dealer)
    for call in calls {
        let seat = try #require(auction.turn)
        let accepted = auction.make(call, by: seat)
        try #require(accepted)
    }
    return auction
}

@Test func fourPassesEndWithoutAContract() throws {
    for dealer in Seat.allCases {
        var auction = try playAuction([.pass, .pass, .pass], dealer: dealer)
        #expect(auction.turn != nil)
        auction.make(.pass, by: dealer.next.next.next)
        #expect(auction.turn == nil)
        #expect(auction.contract == nil)
        #expect(auction.legalCalls.isEmpty)
        auction.make(.bid(1, .clubs), by: dealer)
        #expect(auction.history.count == 4)
    }
}

@Test func enforceSeatAndAscendingContracts() throws {
    var auction = Auction(dealer: .north)
    #expect(auction.legalCalls.count == 36)
    auction.make(.double, by: .north)
    auction.make(.bid(0, .clubs), by: .north)
    auction.make(.bid(8, nil), by: .north)
    auction.make(.pass, by: .east)
    #expect(auction.history.isEmpty)
    for level in 1...7 {
        let strains: [Suit?] = [.clubs, .diamonds, .hearts, .spades, nil]
        for suit in strains {
            let call = AuctionCall.bid(level, suit)
            let seat = try #require(auction.turn)
            let accepted = auction.make(call, by: seat)
            #expect(accepted)
            #expect(!auction.legalCalls.contains(call))
        }
    }
    #expect(auction.legalCalls == [.pass, .double])
}

@Test func delayedDoubleRedoubleAndNewContract() throws {
    var auction = try playAuction([.bid(1, .clubs), .pass])
    #expect(!auction.legalCalls.contains(.double))
    auction.make(.pass, by: .north)
    #expect(auction.legalCalls.contains(.double))
    auction.make(.double, by: .east)
    #expect(auction.legalCalls.contains(.redouble))
    auction.make(.pass, by: .south)
    #expect(!auction.legalCalls.contains(.redouble))
    auction.make(.pass, by: .west)
    auction.make(.redouble, by: .north)
    #expect(!auction.legalCalls.contains(.double))
    #expect(!auction.legalCalls.contains(.redouble))
    auction.make(.bid(1, .hearts), by: .east)
    #expect(auction.legalCalls.contains(.double))
    for seat in [Seat.south, .west, .north] { auction.make(.pass, by: seat) }
    #expect(auction.contract?.doubling == .undoubled)
    #expect(auction.contract?.declarer == .east)
}

@Test func firstPlayerOfWinningSideToNameStrainDeclares() throws {
    let auction = try playAuction([.bid(1, .hearts), .bid(1, .spades), .pass, .bid(2, .hearts),
                                   .pass, .bid(4, .hearts), .double, .pass, .pass, .pass])
    let contract = try #require(auction.contract)
    #expect(contract.declarer == .east)
    #expect(contract.trump == .hearts)
    #expect(contract.lead == .south)
    #expect(contract.target == 10)
    #expect(contract.doubling == .doubled)
}

@Test func redoubledNoTrumpAndPassReset() throws {
    let auction = try playAuction([.bid(1, nil), .pass, .bid(3, nil), .double, .redouble,
                                   .pass, .pass, .pass])
    let contract = try #require(auction.contract)
    #expect(contract.declarer == .south)
    #expect(contract.trump == nil)
    #expect(contract.level == 3)
    #expect(contract.doubling == .redoubled)
}

@Test func freeTableRotatesHandsAndRestarts() {
    let deal = Deal.random(dealer: .west)
    var table = FreeAuction(deal: deal, vulnerability: .eastWest)
    for seat in [Seat.west, .north, .east, .south] {
        #expect(table.hand == deal[seat])
        table.choose(.pass)
    }
    #expect(table.hand == nil)
    table.restart()
    #expect(table.hand == deal[.west])
    #expect(table.auction.history.isEmpty)
    #expect(table.vulnerability == .eastWest)
}

@Test func coachedAuctionsCompleteAndCanBranch() throws {
    for _ in 0..<50 {
        var round = AuctionPractice.deal()
        let initial = round.auction.history
        let hand = round.hand
        round.proceed()
        round.choose(.bid(8, nil))
        #expect(round.attempt == nil)
        #expect(round.feedback == nil)
        let alternative = AuctionCall.bid(7, nil)
        round.choose(alternative)
        round.choose(.pass)
        #expect(round.attempt == alternative)
        var free = round.explore()
        #expect(free.auction.history.last?.call == alternative)
        #expect(free.auction.turn == .west)
        #expect(free.vulnerability == round.vulnerability)
        for _ in 0..<3 { free.choose(.pass) }
        #expect(free.auction.contract?.level == 7)
        round.retry()
        #expect(round.attempt == nil)
        #expect(round.auction.history == initial)
        for _ in 0..<10 where round.auction.turn != nil {
            #expect(round.auction.turn == .south)
            round.choose(.pass)
            let step = try #require(round.feedback)
            #expect(round.auction.legalCalls.contains(step.call))
            round.proceed()
        }
        #expect(round.auction.turn == nil)
        #expect(round.auction.contract != nil)
        let played = round.auction.history.filter { $0.seat == .south }.map(\.call)
        #expect(played == round.review.map(\.call))
        round.restart()
        #expect(round.hand == hand)
        #expect(round.auction.history == initial)
        #expect(round.review.isEmpty)
    }
}

@Test func staymanInvitationUsesTheOpenerStrength() throws {
    let partner = try holding("AQ2 K872 Q73 865")
    for (cards, last) in [("K74 AQ53 K95 743", AuctionCall.pass),
                          ("K74 AQ53 K95 Q43", AuctionCall.bid(4, .hearts))] {
        let opener = try holding(cards)
        let start = try #require(OpeningAdvice(opener))
        let steps = try #require(AuctionPractice.partnership(start, opener: opener, partner: partner))
        let expected: [AuctionCall] = [.bid(2, .clubs), .bid(2, .hearts), .bid(3, .hearts), last]
        #expect(steps.map(\.call) == expected)
    }
}

@Test func guidedCompetitionDistinguishesOvercallAndDouble() throws {
    let bidder = try holding("AK74 Q853 K952 7")
    let partner = try holding("Q983 K62 843 852")
    let steps = try #require(AuctionPractice.compete(.one(.clubs), bidder: bidder,
                                                     partner: partner, risk: .neither))
    #expect(steps.map(\.call) == [AuctionCall.double, .bid(1, .spades), .pass])
    let overcaller = try holding("KQ874 K83 952 72")
    let supporter = try holding("A32 Q52 843 J853")
    let raised = try #require(AuctionPractice.compete(.one(.hearts), bidder: overcaller,
                                                      partner: supporter, risk: .neither))
    #expect(raised.map(\.call) == [AuctionCall.bid(1, .spades), .bid(2, .spades)])
}

@Test func strongClubsWaitingReplyReachesGame() throws {
    let opener = try holding("AKQ4 AK3 K95 A43")
    let partner = try holding("872 862 Q732 852")
    let start = try #require(OpeningAdvice(opener))
    let steps = try #require(AuctionPractice.partnership(start, opener: opener, partner: partner))
    let expected: [AuctionCall] = [.bid(2, .diamonds), .bid(2, nil), .bid(3, nil)]
    #expect(steps.map(\.call) == expected)
}

@Test func guidedTakeoutPreservesBothSuitChoices() throws {
    let north = try holding("AJ74 KJ J432 KQ7")
    let south = try holding("KQ52 82 T9 98543")
    let steps = try #require(AuctionPractice.compete(.one(.hearts), bidder: north, partner: south, risk: .neither))
    let reply = try #require(steps.dropFirst().first)
    #expect(reply.call == .bid(1, .spades))
    #expect(reply.alternative == .bid(2, .clubs))
}

@Test func guidedAuctionKeepsAlternativeRaiseAndPreferredLine() throws {
    let opener = try holding("AJ983 KQ7 Q6 K42")
    let partner = try holding("KQ74 2 A5432 875")
    let start = try #require(OpeningAdvice(opener))
    let steps = try #require(AuctionPractice.partnership(start, opener: opener, partner: partner))
    let response = try #require(steps.first)
    #expect(response.call == .bid(2, .spades))
    #expect(response.alternative == .bid(3, .spades))
    #expect(steps.last?.call == .pass)
}

@Test func guidedDoublerRaisesAfterAnInvitationalJump() throws {
    let bidder = try holding("AK74 AQ53 K95 72")
    let partner = try holding("QJ83 K62 A43 853")
    let steps = try #require(AuctionPractice.compete(.one(.clubs), bidder: bidder, partner: partner, risk: .both))
    #expect(steps.map(\.call) == [AuctionCall.double, .bid(2, .spades), .bid(4, .spades)])
}
