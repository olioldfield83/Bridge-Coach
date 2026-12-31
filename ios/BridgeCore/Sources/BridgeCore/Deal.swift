public enum Suit: Int, CaseIterable, Sendable {
    case spades, hearts, diamonds, clubs
}

public enum Rank: Int, CaseIterable, Sendable {
    case two = 2, three, four, five, six, seven, eight, nine, ten
    case jack, queen, king, ace

    public var symbol: String {
        switch self {
        case .ace: "A"
        case .king: "K"
        case .queen: "Q"
        case .jack: "J"
        case .ten: "T"
        default: String(rawValue)
        }
    }
}

public struct Card: Hashable, Sendable {
    public let suit: Suit
    public let rank: Rank

    public init(_ suit: Suit, _ rank: Rank) {
        self.suit = suit
        self.rank = rank
    }
}

public enum Seat: Int, CaseIterable, Sendable {
    case north, east, south, west

    public var next: Seat {
        switch self {
        case .north: .east
        case .east: .south
        case .south: .west
        case .west: .north
        }
    }
}

/// A complete starting hand. The sort order is for display, not trick scoring.
public struct Hand: Equatable, Sendable {
    public let cards: [Card]

    public init?(cards: [Card]) {
        guard cards.count == 13, Set(cards).count == 13 else { return nil }
        self.init(dealt: cards)
    }

    fileprivate init(dealt: [Card]) {
        cards = dealt.sorted { lhs, rhs in
            if lhs.suit == rhs.suit { return lhs.rank.rawValue > rhs.rank.rawValue }
            return lhs.suit.rawValue < rhs.suit.rawValue
        }
    }

    public func ranks(in suit: Suit) -> [Rank] {
        cards.filter { $0.suit == suit }.map(\.rank)
    }
}

public struct Deck: Sendable {
    public private(set) var cards: [Card]

    public init() {
        cards = Suit.allCases.flatMap { suit in
            Rank.allCases.map { Card(suit, $0) }
        }
    }

    public mutating func shuffle<R: RandomNumberGenerator>(using generator: inout R) {
        cards.shuffle(using: &generator)
    }

    /// Deal in the current deck order, starting to the dealer's left.
    public func deal(dealer: Seat) -> Deal {
        Deal(deck: self, dealer: dealer)
    }
}

public struct Deal: Equatable, Sendable {
    public let dealer: Seat
    private let hands: [Hand]

    fileprivate init(deck: Deck, dealer: Seat) {
        self.dealer = dealer
        var rows = Array(repeating: [Card](), count: Seat.allCases.count)
        var recipient = dealer.next
        for card in deck.cards {
            rows[recipient.rawValue].append(card)
            recipient = recipient.next
        }
        hands = rows.map { Hand(dealt: $0) }
    }

    public subscript(seat: Seat) -> Hand { hands[seat.rawValue] }

    public static func random(dealer: Seat = .north) -> Deal {
        var generator = SystemRandomNumberGenerator()
        var deck = Deck()
        deck.shuffle(using: &generator)
        return deck.deal(dealer: dealer)
    }
}
