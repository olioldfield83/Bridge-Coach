import BridgeCore
import Testing

@Test func leadAgreementDependsOnContractAndHolding() throws {
    let hand = try holding("KQJ85 A74 QT63 2")
    #expect(LeadAdvice(hand: hand, suit: .spades, game: .noTrump)?.card.rank == .king)
    #expect(LeadAdvice(hand: hand, suit: .diamonds, game: .noTrump)?.card.rank == .three)
    #expect(LeadAdvice(hand: hand, suit: .spades, game: .spades) == nil)
    #expect(LeadAdvice(hand: hand, suit: .clubs, game: .hearts) == nil)
    let other = try holding("AK87 92 KQ54 732")
    #expect(LeadAdvice(hand: other, suit: .spades, game: .hearts)?.card.rank == .ace)
    #expect(LeadAdvice(hand: other, suit: .hearts, game: .spades)?.card.rank == .nine)
    #expect(LeadAdvice(hand: other, suit: .diamonds, game: .spades)?.card.rank == .king)
    #expect(LeadAdvice(hand: other, suit: .diamonds, game: .noTrump) == nil)
}

@Test func generatedLeadIsHeldAndRetryKeepsIt() throws {
    for _ in 0..<30 {
        var round = LeadPractice.deal()
        let expected = round.advice.card
        #expect(round.hand.cards.contains(expected))
        let other = try #require(round.hand.cards.first { $0.suit == expected.suit && $0 != expected })
        round.choose(other)
        round.choose(expected)
        #expect(round.answer == other)
        round.retry()
        #expect(round.answer == nil)
        #expect(round.advice.card == expected)
    }
}
