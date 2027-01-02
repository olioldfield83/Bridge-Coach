@testable import BridgeCore
import Testing

@Test func noContractBeforeClosureOrAfterFourPasses() {
    var free = FreeAuction(deal: Deck().deal(dealer: .east), vulnerability: .both)
    for _ in 0..<4 {
        #expect(free.contractPlay == nil)
        free.choose(.pass)
    }
    #expect(free.auction.turn == nil)
    #expect(free.contractPlay == nil)
    free.restart()
    free.choose(.bid(1, .diamonds))
    #expect(free.contractPlay == nil)
}

@Test func northDeclaresAfterSouthRaisesAndRemainsDummy() throws {
    let deal = Deck().deal(dealer: .north)
    var free = FreeAuction(deal: deal, vulnerability: .northSouth)
    for call in [AuctionCall.bid(1, .hearts), .pass, .bid(2, .hearts), .pass, .pass, .pass] {
        free.choose(call)
    }
    var table = try #require(free.contractPlay)
    #expect(table.contract.declarer == .north)
    #expect(table.dummy == .south)
    #expect(table.current.first?.seat == .east)
    #expect(table.turn == .south)
    #expect(table.plan?.target == 8)
    #expect(table.visible(.south) == deal[.south].cards)
    #expect(table.visible(.north) == deal[.north].cards)
    #expect(table.visible(.east) == nil)
    let illegal = try #require(deal[.north].cards.first)
    let original = table.current
    table.choose(illegal)
    #expect(table.current == original)
    let card = try #require(table.legal.first)
    table.choose(card)
    #expect(table.plan == nil)
    #expect(table.turn == .north)
}

@Test func defendAsSouthWithoutExposingDummyBeforeTheLead() throws {
    let deal = Deck().deal(dealer: .east)
    var free = FreeAuction(deal: deal, vulnerability: .eastWest)
    for call in [AuctionCall.bid(5, .clubs), .double, .redouble, .pass, .pass, .pass] {
        free.choose(call)
    }
    var table = try #require(free.contractPlay)
    #expect(table.turn == .south)
    #expect(table.contract.doubling == .redoubled)
    #expect(table.target == 3)
    #expect(table.visible(.west) == nil)
    #expect(table.visible(.north) == nil)
    #expect(table.visible(.east) == nil)
    #expect(table.legal == deal[.south].cards)
    let lead = try #require(table.legal.first)
    table.choose(lead)
    #expect(table.paused)
    #expect(table.legal.isEmpty)
    #expect(table.visible(.west)?.count == 12)
    #expect(table.visible(.north) == nil)
    #expect(table.analysis == nil)
    table.replay()
    #expect(table.visible(.west) == nil)
    #expect(table.history.isEmpty)
}

@Test func contractPlayPreservesAuctionThroughScoreAndReplay() throws {
    let strains: [Suit?] = [.clubs, .diamonds, .hearts, .spades, nil]
    for declarer in Seat.allCases {
        let deal = Deck().deal(dealer: declarer)
        for (index, strain) in strains.enumerated() {
            let level = [1, 2, 4, 6, 7][index]
            for doubling in [Doubling.undoubled, .doubled, .redoubled] {
                var free = FreeAuction(deal: deal, vulnerability: .eastWest)
                free.choose(.bid(level, strain))
                if doubling != .undoubled { free.choose(.double) }
                if doubling == .redoubled { free.choose(.redouble) }
                for _ in 0..<3 { free.choose(.pass) }
                var table = try #require(free.contractPlay)
                #expect(table.auction.history == free.auction.history)
                #expect(table.vulnerability == .eastWest)
                #expect(table.contract.declarer == declarer)
                #expect(table.contract.trump == strain)
                #expect(table.contract.doubling == doubling)
                let opening = table.current
                var check = BoardPlay(deal: deal, declarer: declarer, trump: strain)
                let ns = declarer == .north || declarer == .south
                for number in 1...13 {
                    #expect(table.score == nil)
                    for _ in 0..<(ns ? 2 : 1) {
                        let seat = try #require(table.turn)
                        #expect(seat == .south || (ns && seat == .north))
                        let choice = try #require(table.legal.first)
                        table.choose(choice)
                    }
                    #expect(table.history.count == number)
                    let trick = try #require(table.history.last)
                    for action in trick.plays { try check.play(action.card, from: action.seat) }
                    #expect(table.paused == (number < 13))
                    table.nextTrick()
                }
                let expected = try check.score(level: level, vulnerability: .eastWest, doubling: doubling)
                #expect(table.score == expected)
                let report = try #require(table.analysis)
                #expect(report.game == table.contract)
                #expect(report.made == (check.declarerTricks >= level + 6))
                #expect(report.taken == table.taken)
                #expect(report.target == table.target)
                for seat in Seat.allCases {
                    #expect(report.cards(seat, before: 1) == deal[seat].cards)
                }
                let deciding = report.rounds[report.settledAt - 1]
                #expect(deciding.northSouth == table.target || deciding.eastWest == 14 - table.target)
                table.replay()
                #expect(table.current == opening)
                #expect(table.history.isEmpty)
                #expect(table.analysis == nil)
                #expect(table.score == nil)
            }
        }
    }
}

@Test func guidedAuctionContinuesWithSouthsOriginalCards() throws {
    var lesson = AuctionPractice.deal()
    let original = lesson.hand
    #expect(lesson.contractPlay == nil)
    for _ in 0..<12 where lesson.auction.turn != nil {
        lesson.choose(.pass)
        lesson.proceed()
    }
    let round = try #require(lesson.contractPlay)
    #expect(round.auction.history == lesson.auction.history)
    #expect(round.vulnerability == lesson.vulnerability)
    #expect(round.visible(.south) == original.cards)
    lesson.restart()
    #expect(lesson.contractPlay == nil)
}
