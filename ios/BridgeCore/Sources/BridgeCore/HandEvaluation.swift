public extension Rank {
    var highCardPoints: Int {
        switch self {
        case .ace: 4
        case .king: 3
        case .queen: 2
        case .jack: 1
        default: 0
        }
    }
}

public struct SuitEvaluation: Equatable, Sendable {
    public let suit: Suit
    public let length: Int
    public let highCardPoints: Int
    public let losers: Int

    fileprivate init(suit: Suit, ranks: [Rank]) {
        self.suit = suit
        length = ranks.count
        highCardPoints = ranks.reduce(0) { $0 + $1.highCardPoints }

        // Basic LTC: only the ace counts in a singleton, A/K in a doubleton.
        let honours: [Rank] = [.ace, .king, .queen]
        losers = honours.prefix(ranks.count).filter { !ranks.contains($0) }.count
    }
}

/// Describes a starting hand independently of position or bidding agreements.
public struct HandEvaluation: Equatable, Sendable {
    /// Spades, hearts, diamonds, clubs, including voids.
    public let suits: [SuitEvaluation]
    /// Longest suit first, regardless of suit identity.
    public let shape: [Int]

    public init(_ hand: Hand) {
        let breakdown = Suit.allCases.map { suit in
            SuitEvaluation(suit: suit, ranks: hand.ranks(in: suit))
        }
        suits = breakdown
        shape = breakdown.map(\.length).sorted(by: >)
    }

    public var highCardPoints: Int { suits.reduce(0) { $0 + $1.highCardPoints } }
    public var losingTrickCount: Int { suits.reduce(0) { $0 + $1.losers } }
    public var ruleOf20: Int { highCardPoints + shape[0] + shape[1] }
    public var meetsRuleOf20: Bool { ruleOf20 >= 20 }

    public var isBalanced: Bool {
        shape == [4, 3, 3, 3] || shape == [4, 4, 3, 2] || shape == [5, 3, 3, 2]
    }
}
