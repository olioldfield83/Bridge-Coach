import Testing
@testable import BridgeCore

private func fourthSeat(_ ranks: [Rank], remaining: [Card]) throws -> TrickReview {
    let deal = Deck().deal(dealer: .south)
    var play = BoardPlay(deal: deal, declarer: .south, trump: .hearts)
    for (seat, rank) in zip([Seat.west, .north, .east, .south], ranks) {
        try play.play(Card(.spades, rank), from: seat)
    }
    let trick = try #require(play.history.first)
    return TrickReview(number: 1, trick: trick, trump: .hearts, remaining: remaining)
}

@Test func fourthSeatReviewUsesOnlyLegalAlternatives() throws {
    let south = [Card(.spades, .five), Card(.spades, .nine), Card(.spades, .king), Card(.hearts, .four)]
    let duck = try fourthSeat([.ten, .three, .queen, .five], remaining: south)
    #expect(duck.finding == .duck)
    #expect(duck.explanation.contains("king of spades"))
    let forced = try fourthSeat([.ace, .three, .queen, .five], remaining: south)
    #expect(forced.finding == .lost)
    let high = try fourthSeat([.six, .three, .four, .king], remaining: south)
    #expect(high.finding == .higherThanNeeded)
    #expect(high.explanation.contains("nine of spades"))
    let low = try fourthSeat([.six, .three, .four, .nine], remaining: south)
    #expect(low.finding == .economicalWin)
    let partner = try fourthSeat([.six, .jack, .four, .five], remaining: south)
    #expect(partner.finding == .won)
}

@Test func reviewReconstructsAllTricksAndResets() throws {
    for game in PracticeGame.allCases {
        var table = DeclarerTable(deal: Deck().deal(dealer: .south), game: game, vulnerability: .both)
        for _ in 0..<13 {
            #expect(table.review.isEmpty)
            for _ in 0..<2 {
                let card = try #require(table.legal.last)
                table.choose(card)
            }
            table.nextTrick()
        }
        let review = table.review
        #expect(review.map(\.id) == Array(1...13))
        #expect(review.map(\.trick) == table.history)
        let cards = review.flatMap { $0.trick.plays.map(\.card) }
        #expect(Set(cards).count == 52)
        #expect(review.allSatisfy { !$0.explanation.isEmpty })
        table.restart()
        #expect(table.review.isEmpty)
    }
}

@Test func reviewDistinguishesVoluntaryAndForcedOvertakes() throws {
    let ranks: [Rank] = [.six, .jack, .four, .king]
    let king = Card(.spades, .king)
    let choice = try fourthSeat(ranks, remaining: [king, Card(.spades, .five)])
    #expect(choice.finding == .overtake)
    let forced = try fourthSeat(ranks, remaining: [king, Card(.clubs, .two)])
    #expect(forced.finding == .won)
}

@Test func lastHandOverruffIsRecognised() throws {
    var board = BoardPlay(deal: Deck().deal(dealer: .south), declarer: .south, trump: .diamonds)
    let rounds: [(Suit, [Rank])] = [
        (.spades, [.ace, .three, .four, .five]),
        (.spades, [.ten, .seven, .eight, .nine]),
        (.spades, [.six, .jack, .queen, .king]),
        (.hearts, [.four, .king, .two, .three])
    ]
    for (suit, ranks) in rounds {
        for rank in ranks {
            let seat = try #require(board.turn)
            try board.play(Card(suit, rank), from: seat)
        }
    }
    try board.play(Card(.spades, .two), from: .west)
    try board.play(Card(.diamonds, .five), from: .north)
    try board.play(Card(.diamonds, .six), from: .east)
    let remaining = board.remaining(for: .south)
    try board.play(Card(.diamonds, .seven), from: .south)
    let trick = try #require(board.history.last)
    let review = TrickReview(number: 5, trick: trick, trump: .diamonds, remaining: remaining)
    #expect(review.finding == .overruff)
    #expect(trick.winner == .south)
}

@Test func noTrumpTopTricksCountRoundsAndStopAtMissingHonours() {
    let north = [Card(.hearts, .ace), Card(.hearts, .king), Card(.clubs, .ace)]
    let south = [Card(.hearts, .queen), Card(.hearts, .jack), Card(.clubs, .queen)]
    #expect(DeclarerTable.topTricks(dummy: north, south: south) == 3)
}

@Test func publicTrumpCountSurvivesPausesAndReplay() throws {
    let deal = Deck().deal(dealer: .south)
    var table = DeclarerTable(deal: deal, game: .hearts, vulnerability: .neither)
    let initial = table.outstandingTrumps
    for _ in 0..<13 {
        for _ in 0..<2 {
            let card = try #require(table.legal.first)
            table.choose(card)
        }
        let played = table.history.flatMap(\.plays).filter {
            ($0.seat == .east || $0.seat == .west) && $0.card.suit == .hearts
        }
        // In the ordered pack West and East each start with three hearts.
        #expect(table.outstandingTrumps == 6 - played.count)
        table.nextTrick()
    }
    #expect(table.outstandingTrumps == 0)
    table.restart()
    #expect(table.outstandingTrumps == initial)
    let nt = DeclarerTable(deal: deal, game: .noTrump, vulnerability: .neither)
    #expect(nt.outstandingTrumps == nil)
}
