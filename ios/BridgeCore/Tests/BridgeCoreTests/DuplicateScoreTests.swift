import BridgeCore
import Testing

private func score(_ level: Int, _ trump: Suit?, _ tricks: Int,
                   _ doubling: Doubling = .undoubled, vulnerable: Bool = false) throws -> DuplicateScore {
    try DuplicateScore.calculate(level: level, trump: trump, declarer: .south,
                                 vulnerability: vulnerable ? .northSouth : .eastWest,
                                 doubling: doubling, declarerTricks: tricks)
}

@Test func onlyContractPointsQualifyForGame() throws {
    let part = try score(2, nil, 9)
    #expect(part.contractPoints == 70)
    #expect(part.overtrickPoints == 30)
    #expect(part.partScoreOrGameBonus == 50)
    #expect(part.declarerTotal == 150)
    #expect(try score(3, nil, 9).declarerTotal == 400)
    #expect(try score(3, nil, 10, vulnerable: true).declarerTotal == 630)
    #expect(try score(4, nil, 10, vulnerable: true).declarerTotal == 630)
    #expect(try score(3, .hearts, 10).declarerTotal == 170)
    #expect(try score(4, .spades, 10).declarerTotal == 420)
    #expect(try score(4, .clubs, 11).declarerTotal == 150)
    #expect(try score(5, .diamonds, 11, vulnerable: true).declarerTotal == 600)
}

@Test func doublingCanReachGameAndChangesOvertricks() throws {
    #expect(try score(2, .clubs, 8, .doubled).declarerTotal == 180)
    let game = try score(2, .hearts, 9, .doubled)
    #expect(game.contractPoints == 120)
    #expect(game.overtrickPoints == 100)
    #expect(game.partScoreOrGameBonus == 300)
    #expect(game.doublingBonus == 50)
    #expect(game.declarerTotal == 570)
    #expect(try score(1, nil, 8, .doubled, vulnerable: true).declarerTotal == 380)
    #expect(try score(1, nil, 8, .redoubled).declarerTotal == 760)
    #expect(try score(1, .clubs, 8, .redoubled, vulnerable: true).declarerTotal == 630)
}

@Test func slamsDependOnLevelBid() throws {
    #expect(try score(5, .hearts, 13).slamBonus == 0)
    #expect(try score(6, .spades, 13).declarerTotal == 1010)
    #expect(try score(6, nil, 12, vulnerable: true).declarerTotal == 1440)
    #expect(try score(7, .clubs, 13).declarerTotal == 1440)
    #expect(try score(7, nil, 13, .redoubled, vulnerable: true).declarerTotal == 2980)
}

@Test func penaltiesUseEachUndertrickBand() throws {
    for down in 1...5 {
        for vulnerable in [false, true] {
            let expected = vulnerable ? [200, 500, 800, 1100, 1400] : [100, 300, 500, 800, 1100]
            let tricks = 10 - down
            let plain = try score(4, .hearts, tricks, vulnerable: vulnerable)
            #expect(plain.declarerTotal == -down * (vulnerable ? 100 : 50))
            let doubled = try score(4, .hearts, tricks, .doubled, vulnerable: vulnerable)
            #expect(doubled.penalty == expected[down - 1])
            #expect(doubled.declarerTotal == -doubled.penalty)
            let redoubled = try score(4, .hearts, tricks, .redoubled, vulnerable: vulnerable)
            #expect(redoubled.declarerTotal == -2 * doubled.penalty)
        }
    }
    #expect(try score(7, nil, 0, .redoubled, vulnerable: true).declarerTotal == -7600)
}

@Test func partnershipScoresAndPassedOutBoards() throws {
    #expect(DuplicateScore.passedOut.declarer == nil)
    #expect(DuplicateScore.passedOut.northSouth == 0)
    #expect(DuplicateScore.passedOut.eastWest == 0)
    for seat in Seat.allCases {
        let ns = seat == .north || seat == .south
        for risk in Vulnerability.allCases {
            let result = try DuplicateScore.calculate(level: 3, trump: nil, declarer: seat,
                                                       vulnerability: risk, declarerTricks: 8)
            let vulnerable = risk == .both || risk == (ns ? .northSouth : .eastWest)
            let loss = vulnerable ? 100 : 50
            #expect(result.northSouth == (ns ? -loss : loss))
            #expect(result.eastWest == -result.northSouth)
        }
    }
}

@Test func rejectInvalidContractsAndTrickCounts() {
    for level in [0, 8] {
        #expect(throws: ScoringError.invalidLevel) { try score(level, nil, 9) }
    }
    for tricks in [-1, 14] {
        #expect(throws: ScoringError.invalidTrickCount) { try score(3, nil, tricks) }
    }
}

@Test func scoreUsesFinishedBoard() throws {
    var board = BoardPlay(deal: Deck().deal(dealer: .north), declarer: .east, trump: .diamonds)
    #expect(throws: ScoringError.incompleteBoard) {
        try board.score(level: 3, vulnerability: .eastWest)
    }
    for _ in 0..<52 {
        let seat = try #require(board.turn)
        let card = try #require(board.legalCards.first)
        try board.play(card, from: seat)
    }
    let result = try board.score(level: 3, vulnerability: .eastWest, doubling: .doubled)
    let expected = try DuplicateScore.calculate(level: 3, trump: .diamonds, declarer: .east,
                                                vulnerability: .eastWest, doubling: .doubled,
                                                declarerTricks: board.declarerTricks)
    #expect(result == expected)
}
