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
