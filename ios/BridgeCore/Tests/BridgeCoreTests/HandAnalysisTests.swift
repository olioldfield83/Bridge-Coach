@testable import BridgeCore
import Testing

private func openingMoment(_ rank: Rank, defender: Seat? = nil, extra: [Card] = []) throws -> HandAnalysis.Moment? {
    let deal = Deck().deal(dealer: .south)
    var board = BoardPlay(deal: deal, declarer: .south, trump: .hearts)
    for (seat, value) in zip([Seat.west, .north, .east, .south], [Rank.six, .three, .four, rank]) {
        try board.play(Card(.spades, value), from: seat)
    }
    let trick = try #require(board.history.first)
    let winning = try #require(trick.plays.first { $0.seat == trick.winner })
    return HandAnalysis.inspect(1, trick: trick, remaining: [Card(.spades, rank)] + extra, played: [],
                                trump: .hearts, defender: defender, winner: winning, ruffed: false)
}

@Test func fourthSeatAnalysisOnlyOffersLegalCardsToTheActingSide() throws {
    let trump = Card(.hearts, .ace)
    let nine = Card(.spades, .nine)
    let king = Card(.spades, .king)
    let forced = try openingMoment(.five, extra: [trump])
    #expect(forced == nil)
    let missed = try openingMoment(.five, extra: [trump, king, nine])
    #expect(missed?.finding == .declinedWinner)
    #expect(missed?.alternative == nine)
    let high = try openingMoment(.king, extra: [nine])
    #expect(high?.finding == .cheaperWinner)
    let low = try openingMoment(.nine, extra: [king])
    #expect(low?.finding == .keptHighCard)
    #expect(low?.alternative == king)
    let east = try openingMoment(.five, defender: .east, extra: [king])
    #expect(east == nil)
}

private func verifyReport(_ report: HandAnalysis, deal: Deal, history: [CompletedTrick]) throws {
    #expect(report.rounds.count == 13)
    #expect(report.cards(.north, before: 0).isEmpty)
    #expect(report.cards(.south, before: 14).isEmpty)
    var board = BoardPlay(deal: deal, declarer: .south, trump: report.game.trump)
    let target = report.game.level + 6
    for round in report.rounds {
        for seat in Seat.allCases {
            #expect(report.cards(seat, before: round.id) == board.remaining(for: seat))
        }
        for play in history[round.id - 1].plays {
            if let moment = round.moment, moment.play == play, let alternative = moment.alternative {
                #expect(board.legalCards.contains(alternative))
                #expect(alternative != play.card)
            }
            try board.play(play.card, from: play.seat)
        }
        #expect(round.northSouth == board.declarerTricks)
        #expect(round.eastWest == board.defenderTricks)
        if let trump = report.game.trump {
            let left = Seat.allCases.flatMap { board.remaining(for: $0) }.filter { $0.suit == trump }
            #expect(round.trumpsLeft == left.count)
        } else {
            #expect(round.trumpsLeft == nil)
        }
        let settled = board.declarerTricks >= target || board.defenderTricks >= 14 - target
        #expect(settled == (round.id >= report.settledAt))
    }
    #expect(report.made == (board.declarerTricks >= target))
    #expect(report.priorities.count <= 4)
    #expect(Set(report.priorities.map(\.id)).count == report.priorities.count)
}

@Test func declarerAnalysisRequiresCompletionAndReconstructsAllCards() throws {
    for game in PracticeGame.allCases {
        let deal = Deck().deal(dealer: .south)
        var table = DeclarerTable(deal: deal, game: game, vulnerability: .both)
        let startingCount = table.openingPlan?.count
        for _ in 0..<13 {
            for _ in 0..<2 {
                #expect(table.analysis == nil)
                let card = try #require(table.legal.first)
                table.choose(card)
            }
            table.nextTrick()
        }
        let report = try #require(table.analysis)
        #expect(report.target == table.target)
        #expect(report.taken == table.taken)
        #expect(report.openingCount == startingCount)
        #expect(report.moments.allSatisfy { $0.play.seat == .north || $0.play.seat == .south })
        try verifyReport(report, deal: deal, history: table.history)
        table.restart()
        #expect(table.analysis == nil)
    }
}

@Test func defenceAnalysisOnlyAssessesTheSelectedSeat() throws {
    for position in DefenceTable.Position.allCases {
        for game in PracticeGame.allCases {
            let deal = Deck().deal(dealer: .south)
            var table = DefenceTable(deal: deal, position: position, game: game, vulnerability: .neither)
            for _ in 0..<13 {
                #expect(table.analysis == nil)
                let card = try #require(table.legal.last)
                table.choose(card)
                table.nextTrick()
            }
            let report = try #require(table.analysis)
            #expect(report.target == table.target)
            #expect(report.taken == table.taken)
            #expect(report.openingCount == nil)
            #expect(report.moments.allSatisfy { $0.play.seat == position.seat })
            try verifyReport(report, deal: deal, history: table.history)
            table.restart()
            #expect(table.analysis == nil)
        }
    }
}
