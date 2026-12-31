import Testing
import BridgeCore

private func evaluate(_ holdings: [String]) throws -> HandEvaluation {
    let cards = try zip(Suit.allCases, holdings).flatMap { suit, holding in
        try holding.map { character in
            let rank = Rank.allCases.first { $0.symbol == String(character) }
            return Card(suit, try #require(rank))
        }
    }
    return HandEvaluation(try #require(Hand(cards: cards)))
}

@Test func honoursAndSpotCards() {
    #expect(Rank.allCases.map(\.highCardPoints) == [0,0,0,0,0,0,0,0,0,1,2,3,4])
}

@Test func openingLessonBreakdown() throws {
    let result = try evaluate(["KQ74", "A83", "K95", "J72"])
    #expect(result.suits.map(\.suit) == [.spades, .hearts, .diamonds, .clubs])
    #expect(result.suits.map(\.highCardPoints) == [5, 4, 3, 1])
    #expect(result.highCardPoints == 13)
    #expect(result.suits.map(\.losers) == [1, 2, 2, 3])
    #expect(result.losingTrickCount == 8)
    #expect(result.ruleOf20 == 20)
    #expect(result.isBalanced)
}

@Test func shapeAndSuitOrderAreDistinct() throws {
    let hand = try evaluate(["32", "K74", "A84", "QJ932"])
    #expect(hand.suits.map(\.length) == [2, 3, 3, 5])
    #expect(hand.shape == [5, 3, 3, 2])
    #expect(hand.isBalanced)
    let balanced = try evaluate(["32", "K743", "A84", "QJ92"])
    #expect(balanced.isBalanced)
    let unbalanced = try evaluate(["2", "K743", "A843", "QJ92"])
    #expect(!unbalanced.isBalanced)
    let longSuit = try evaluate(["32", "K74", "A8", "QJ9432"])
    #expect(!longSuit.isBalanced)
}

@Test func ruleOf20Boundary() throws {
    let below = try evaluate(["62", "73", "K853", "AK742"])
    let exact = try evaluate(["62", "73", "KJ53", "AK742"])
    let above = try evaluate(["62", "73", "KQ53", "AK742"])
    #expect(below.ruleOf20 == 19)
    #expect(!below.meetsRuleOf20)
    #expect(exact.ruleOf20 == 20)
    #expect(exact.meetsRuleOf20)
    #expect(above.ruleOf20 == 21)
    #expect(above.meetsRuleOf20)
    #expect(!exact.isBalanced)
}

@Test func basicLosingTrickCount() throws {
    let short = try evaluate(["", "K", "Q2", "AKQJT98765"])
    #expect(short.suits.map(\.losers) == [0, 1, 2, 0])
    let controls = try evaluate(["A", "AK", "K2", "Q9876543"])
    #expect(controls.suits.map(\.losers) == [0, 0, 1, 2])
    let maximum = try evaluate(["5432", "432", "432", "432"])
    #expect(maximum.losingTrickCount == 12)
    let minimum = try evaluate(["AKQJ", "AKQ", "AKQ", "AKQ"])
    #expect(minimum.losingTrickCount == 0)
    #expect(minimum.highCardPoints == 37)
}

@Test func fortyPointsAcrossEachBoard() {
    for _ in 0..<100 {
        let board = Deal.random()
        let values = Seat.allCases.map { HandEvaluation(board[$0]) }
        let total = values.reduce(0) { $0 + $1.highCardPoints }
        #expect(total == 40)
        for value in values {
            #expect(value.shape.reduce(0, +) == 13)
            #expect((0...12).contains(value.losingTrickCount))
        }
    }
}
