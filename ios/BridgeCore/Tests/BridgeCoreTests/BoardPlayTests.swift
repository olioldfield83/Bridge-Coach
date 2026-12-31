import Testing
import BridgeCore

@Test func leadIsLeftOfDeclarerRegardlessOfDealer() {
    for dealer in Seat.allCases {
        for declarer in Seat.allCases {
            let board = BoardPlay(deal: Deck().deal(dealer: dealer), declarer: declarer, trump: nil)
            #expect(board.turn == declarer.next)
            #expect(board.legalCards.count == 13)
        }
    }
}

private func assertRejected(_ reason: PlayError, _ card: Card, from seat: Seat,
                            in board: inout BoardPlay) {
    let before = board
    do {
        try board.play(card, from: seat)
        Issue.record("Illegal play accepted")
    } catch {
        #expect((error as? PlayError) == reason)
    }
    #expect(board == before)
}

@Test func illegalMovesDoNotChangeTheBoard() throws {
    var board = BoardPlay(deal: Deck().deal(dealer: .south), declarer: .south, trump: .hearts)
    assertRejected(.wrongTurn, Card(.spades, .three), from: .north, in: &board)
    assertRejected(.cardNotHeld, Card(.spades, .three), from: .west, in: &board)
    try board.play(Card(.spades, .ace), from: .west)
    #expect(board.turn == .north)
    #expect(board.requiredSuit == .spades)
    #expect(board.legalCards.count == 3)
    assertRejected(.mustFollowSuit(.spades), Card(.hearts, .two), from: .north, in: &board)
    for seat in [Seat.north, .east, .south] {
        let card = try #require(board.legalCards.first)
        try board.play(card, from: seat)
    }
    #expect(board.turn == .west)
    #expect(board.defenderTricks == 1)
    assertRejected(.cardNotHeld, Card(.spades, .ace), from: .west, in: &board)
}

// In deck order West has four spades and the others have three each.
private func fourthRound(trump: Suit?) throws -> BoardPlay {
    var board = BoardPlay(deal: Deck().deal(dealer: .south), declarer: .south, trump: trump)
    let rounds: [[Rank]] = [
        [.six, .three, .four, .five],
        [.ten, .seven, .eight, .nine],
        [.ace, .jack, .queen, .king]
    ]
    for round in rounds {
        for (seat, rank) in zip([Seat.west, .north, .east, .south], round) {
            try board.play(Card(.spades, rank), from: seat)
        }
    }
    try board.play(Card(.spades, .two), from: .west)
    return board
}

@Test func dummyWinsForDeclarerAndLeadsNext() throws {
    var board = BoardPlay(deal: Deck().deal(dealer: .south), declarer: .south, trump: nil)
    try board.play(Card(.spades, .two), from: .west)
    try board.play(Card(.spades, .jack), from: .north)
    try board.play(Card(.spades, .four), from: .east)
    try board.play(Card(.spades, .five), from: .south)
    #expect(board.turn == .north)
    #expect(board.declarerTricks == 1)
    #expect(board.defenderTricks == 0)
}

@Test func lowTrumpBeatsHighDiscardAndLowerTrump() throws {
    var board = try fourthRound(trump: .hearts)
    try board.play(Card(.hearts, .six), from: .north)
    try board.play(Card(.diamonds, .ace), from: .east)
    try board.play(Card(.hearts, .four), from: .south)
    #expect(board.history.last?.winner == .north)
}

@Test func discardAndOverruff() throws {
    var board = try fourthRound(trump: .hearts)
    #expect(board.requiredSuit == nil)
    #expect(board.legalCards.count == 10)
    try board.play(Card(.diamonds, .king), from: .north)
    try board.play(Card(.hearts, .seven), from: .east)
    try board.play(Card(.hearts, .eight), from: .south)
    #expect(board.history.last?.winner == .south)
    #expect(board.turn == .south)
    #expect(board.declarerTricks == 1)
}

@Test func highDiscardsCannotWinAtNoTrumps() throws {
    var board = try fourthRound(trump: nil)
    for seat in [Seat.north, .east, .south] {
        let card = try #require(board.legalCards.first)
        try board.play(card, from: seat)
    }
    #expect(board.history.last?.winner == .west)
    #expect(board.turn == .west)
}

@Test func completeBoardsAcrossSeatsAndStrains() throws {
    let strains: [Suit?] = [nil, .spades, .hearts, .diamonds, .clubs]
    for declarer in Seat.allCases {
        for trump in strains {
            var board = BoardPlay(deal: Deal.random(), declarer: declarer, trump: trump)
            for _ in 0..<52 {
                let seat = try #require(board.turn)
                let card = try #require(board.legalCards.first)
                try board.play(card, from: seat)
            }
            #expect(board.isComplete)
            #expect(board.currentTrick.isEmpty)
            #expect(board.legalCards.isEmpty)
            #expect(board.history.count == 13)
            #expect(board.history.allSatisfy { $0.plays.count == 4 })
            let cards = board.history.flatMap { $0.plays.map(\.card) }
            #expect(Set(cards) == Set(Deck().cards))
            #expect(board.declarerTricks + board.defenderTricks == 13)
            #expect(Seat.allCases.allSatisfy { board.remaining(for: $0).isEmpty })
            assertRejected(.boardComplete, cards[0], from: .west, in: &board)
        }
    }
}
