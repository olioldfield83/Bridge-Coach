@testable import BridgeCore
import Testing

@Test func planningStopsAtAGapAndCapsOverlappingWinners() throws {
    let north = try holding("AK A32 QJ92 T765")
    let south = try holding("QJ Q54 AK3 A9432")
    let plan = DeclarerPlan(dummy: north.cards, south: south.cards, game: .noTrump)
    #expect(plan.reference == nil)
    #expect(plan.rows.map(\.winners) == [2, 1, 4, 1])
    #expect(plan.count == 8)
    #expect(plan.toDevelop == 1)
    #expect(plan == DeclarerPlan(dummy: Array(north.cards.reversed()), south: Array(south.cards.reversed()), game: .noTrump))
}

@Test func planningCountsFromLongerDummyAndIdentifiesARuff() throws {
    let north = try holding("AK765 KQJ 987 32")
    let south = try holding("432 A7654 A AK76")
    let plan = DeclarerPlan(dummy: north.cards, south: south.cards, game: .spades)
    #expect(plan.reference == .north)
    #expect(plan.outsideTrumps == 5)
    #expect(plan.rows.map(\.rounds) == [3, 3, 3, 2])
    #expect(plan.rows.map(\.gaps) == [[Rank.queen], [], [.king, .queen], []])
    #expect(plan.rows.filter(\.ruffCandidate).map(\.suit) == [.diamonds])
    #expect(plan.count == 3)
    #expect(plan.toDevelop == 0)
}

@Test func equalTrumpsUseSouthAndCountExcessRisks() throws {
    let north = try holding("A2 AKQ2 7654 987")
    let south = try holding("K43 6543 32 A432")
    let plan = DeclarerPlan(dummy: north.cards, south: south.cards, game: .hearts)
    #expect(plan.reference == .south)
    #expect(plan.rows.map { $0.gaps.count } == [1, 0, 2, 3])
    #expect(plan.count == 6)
    #expect(plan.toDevelop == 3)
}

@Test func voidAndSolidTrumpsDoNotAddLosers() throws {
    let north = [Card(.hearts, .two), Card(.clubs, .king)]
    let south = [Rank.ace, .king, .queen, .jack, .ten, .nine, .eight, .seven].map { Card(.hearts, $0) }
    let plan = DeclarerPlan(dummy: north, south: south, game: .hearts)
    #expect(plan.rows.map(\.rounds) == [0, 2, 0, 0])
    #expect(plan.count == 0)
    #expect(plan.toDevelop == 0)
}

@Test func openingInventoryIsOptionalAndRestoredOnReplay() throws {
    for game in PracticeGame.allCases {
        let deal = Deck().deal(dealer: .south)
        var table = DeclarerTable(deal: deal, game: game, vulnerability: .neither)
        let plan = try #require(table.openingPlan)
        #expect(plan == DeclarerPlan(dummy: table.dummy, south: table.south, game: game))
        #expect(table.current.count == 1)
        #expect(table.taken == 0)
        let card = try #require(table.legal.first)
        table.choose(card)
        #expect(table.openingPlan == nil)
        table.restart()
        #expect(table.openingPlan == plan)
    }
}

@Test func topTricksCannotExceedThirteen() throws {
    let n = try holding("AKQJ AKQJ 32 432")
    let s = try holding("32 432 AKQJ AKQJ")
    let plan = DeclarerPlan(dummy: n.cards, south: s.cards, game: .noTrump)
    #expect(plan.suitTotal == 16)
    #expect(plan.count == 13)
    #expect(plan.toDevelop == 0)
}
