/// Practice contracts are set from the deal. No auction is implied.
public enum PracticeGame: String, CaseIterable, Sendable {
    case noTrump = "3NT", hearts = "4♥", spades = "4♠"

    public var trump: Suit? {
        switch self {
        case .noTrump: nil
        case .hearts: .hearts
        case .spades: .spades
        }
    }

    public var level: Int { trump == nil ? 3 : 4 }
    public var spoken: String { AuctionCall.bid(level, trump).spoken }

    public func fits(_ deal: Deal) -> Bool {
        let south = HandEvaluation(deal[.south])
        let north = HandEvaluation(deal[.north])
        guard (25...29).contains(south.highCardPoints + north.highCardPoints) else { return false }
        if let trump {
            let count = deal[.south].ranks(in: trump).count
            return count >= 4 && count + deal[.north].ranks(in: trump).count >= 8
        }
        return south.isBalanced && north.isBalanced
    }
}

public struct LeadAdvice: Sendable {
    public let card: Card
    public let reason: String

    /// Choose the card within a specified suit, using only West's cards.
    public init?(hand: Hand, suit: Suit, game: PracticeGame) {
        let ranks = hand.ranks(in: suit)
        guard let top = ranks.first, suit != game.trump else { return nil }
        let cardRank: Rank
        if ranks.count >= 3, top.rawValue >= Rank.jack.rawValue,
           top.rawValue - ranks[2].rawValue == 2 {
            cardRank = top
            reason = "The three highest cards touch. Start with the top of the sequence to tell partner about the honours underneath."
        } else if game == .noTrump {
            guard ranks.count >= 4, top.rawValue >= Rank.jack.rawValue,
                  top.rawValue - ranks[1].rawValue > 1,
                  ranks[1].rawValue < Rank.jack.rawValue || ranks[1].rawValue - ranks[2].rawValue > 1 else { return nil }
            cardRank = ranks[3]
            reason = "There is no leading sequence. Count down from your highest card. Fourth highest leaves three higher cards in your hand."
        } else if top == .ace && ranks.contains(.king) {
            cardRank = .ace
            reason = "Our agreement is ace from ace–king. You can see dummy and partner’s signal before deciding whether to continue."
        } else if ranks.count == 2 && top.rawValue <= Rank.ten.rawValue {
            cardRank = top
            reason = "Lead the higher of two small cards. Playing the lower one next helps partner recognise a doubleton and look for a ruff."
        } else if ranks.count >= 3 && top == .king && ranks[1] == .queen {
            cardRank = .king
            reason = "Lead the king from king–queen against a suit contract. Your queen can become a winner once the ace is gone."
        } else { return nil }
        card = Card(suit, cardRank)
    }
}

public struct LeadPractice: Sendable {
    public let game: PracticeGame
    public let hand: Hand
    public let advice: LeadAdvice
    public private(set) var answer: Card?

    public init?(deal: Deal, game: PracticeGame, suit: Suit) {
        guard game.fits(deal), let lead = LeadAdvice(hand: deal[.west], suit: suit, game: game) else { return nil }
        self.game = game
        hand = deal[.west]
        advice = lead
    }

    public static func deal() -> LeadPractice {
        while true {
            let board = Deal.random(dealer: .south)
            for game in PracticeGame.allCases.shuffled() where game.fits(board) {
                for suit in Suit.allCases.shuffled() {
                    if let round = LeadPractice(deal: board, game: game, suit: suit) { return round }
                }
            }
        }
    }

    public mutating func choose(_ card: Card) {
        guard answer == nil, card.suit == advice.card.suit, hand.cards.contains(card) else { return }
        answer = card
    }

    public mutating func retry() { answer = nil }
}
