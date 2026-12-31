import Testing
import BridgeCore

// Repeatable test input only. Production uses the system generator.
private struct TestGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

@Test func standardDeck() {
    let cards = Deck().cards
    #expect(cards.count == 52)
    #expect(Set(cards).count == 52)
    for suit in Suit.allCases {
        #expect(cards.filter { $0.suit == suit }.map(\.rank) == Rank.allCases)
    }
    #expect(Rank.allCases.map(\.symbol).joined() == "23456789TJQKA")
}

@Test func startingHandValidationAndOrdering() throws {
    let spades = Array(Deck().cards.prefix(13))
    #expect(Hand(cards: Array(spades.dropLast())) == nil)
    #expect(Hand(cards: spades + [Card(.clubs, .ace)]) == nil)
    #expect(Hand(cards: Array(spades.dropLast()) + [spades[0]]) == nil)
    let hand = try #require(Hand(cards: spades))
    #expect(hand.ranks(in: .spades).map(\.symbol).joined() == "AKQJT98765432")
    #expect(hand.ranks(in: .clubs).isEmpty)
}

@Test func clockwiseDeal() {
    let deck = Deck()
    let order: [Seat] = [.north, .east, .south, .west]
    for (offset, dealer) in order.enumerated() {
        let board = deck.deal(dealer: dealer)
        #expect(board.dealer == dealer)
        for (i, card) in deck.cards.enumerated() {
            let recipient = order[(offset + i + 1) % 4]
            #expect(board[recipient].cards.contains(card))
        }
    }
}

@Test func shuffleIsReproducibleWithMatchingGenerators() {
    var first = Deck()
    var second = Deck()
    var a = TestGenerator(state: 42)
    var b = a
    first.shuffle(using: &a)
    second.shuffle(using: &b)
    #expect(first.cards != Deck().cards)
    #expect(first.cards == second.cards)
}

@Test func shuffledDealsPreserveAllCards() {
    var generator = TestGenerator(state: 2026)
    let expected = Set(Deck().cards)
    for i in 0..<1000 {
        var deck = Deck()
        deck.shuffle(using: &generator)
        let board = deck.deal(dealer: Seat.allCases[i % 4])
        let all = Seat.allCases.flatMap { board[$0].cards }
        #expect(Set(all) == expected)
        for seat in Seat.allCases {
            let cards = board[seat].cards
            #expect(cards.count == 13)
            #expect(zip(cards, cards.dropFirst()).allSatisfy { pair in
                let (a, b) = pair
                return a.suit == b.suit ? a.rank.rawValue > b.rank.rawValue : a.suit.rawValue < b.suit.rawValue
            })
        }
    }
}
