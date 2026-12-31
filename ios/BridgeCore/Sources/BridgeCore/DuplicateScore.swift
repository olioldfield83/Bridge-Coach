public enum Doubling: Int, CaseIterable, Sendable {
    case undoubled = 1, doubled = 2, redoubled = 4
}

public enum Vulnerability: CaseIterable, Sendable {
    case neither, northSouth, eastWest, both

    public func includes(_ seat: Seat) -> Bool {
        switch self {
        case .neither: false
        case .both: true
        case .northSouth: seat == .north || seat == .south
        case .eastWest: seat == .east || seat == .west
        }
    }
}

public enum ScoringError: Error, Equatable {
    case invalidLevel, invalidTrickCount, incompleteBoard
}

/// Raw duplicate points for one board. Components are unsigned, totals are signed.
public struct DuplicateScore: Equatable, Sendable {
    public let declarer: Seat?
    public let contractPoints: Int
    public let overtrickPoints: Int
    public let partScoreOrGameBonus: Int
    public let slamBonus: Int
    public let doublingBonus: Int
    public let penalty: Int

    public var declarerTotal: Int {
        contractPoints + overtrickPoints + partScoreOrGameBonus + slamBonus + doublingBonus - penalty
    }

    public var northSouth: Int {
        declarer == .east || declarer == .west ? -declarerTotal : declarerTotal
    }

    public var eastWest: Int { -northSouth }

    public static let passedOut = DuplicateScore(declarer: nil)

    private init(declarer: Seat?, contractPoints: Int = 0, overtrickPoints: Int = 0,
                 partScoreOrGameBonus: Int = 0, slamBonus: Int = 0,
                 doublingBonus: Int = 0, penalty: Int = 0) {
        self.declarer = declarer
        self.contractPoints = contractPoints
        self.overtrickPoints = overtrickPoints
        self.partScoreOrGameBonus = partScoreOrGameBonus
        self.slamBonus = slamBonus
        self.doublingBonus = doublingBonus
        self.penalty = penalty
    }

    /// A nil trump suit means no trumps. Tricks include the six book tricks.
    public static func calculate(level: Int, trump: Suit?, declarer: Seat,
                                 vulnerability: Vulnerability, doubling: Doubling = .undoubled,
                                 declarerTricks: Int) throws -> DuplicateScore {
        guard (1...7).contains(level) else { throw ScoringError.invalidLevel }
        guard (0...13).contains(declarerTricks) else { throw ScoringError.invalidTrickCount }

        let vulnerable = vulnerability.includes(declarer)
        let difference = declarerTricks - (level + 6)
        if difference < 0 {
            let penalty = undertrickPenalty(-difference, vulnerable: vulnerable, doubling: doubling)
            return DuplicateScore(declarer: declarer, penalty: penalty)
        }

        let rate = (trump == .clubs || trump == .diamonds) ? 20 : 30
        let contract = (rate * level + (trump == nil ? 10 : 0)) * doubling.rawValue
        // Overtricks never promote a part-score to game or a game to slam.
        let bonus = contract >= 100 ? (vulnerable ? 500 : 300) : 50
        let slam: Int = switch level {
        case 6: vulnerable ? 750 : 500
        case 7: vulnerable ? 1500 : 1000
        default: 0
        }
        let overtrickRate: Int
        let doublingBonus: Int
        switch doubling {
        case .undoubled:
            overtrickRate = rate
            doublingBonus = 0
        case .doubled:
            overtrickRate = vulnerable ? 200 : 100
            doublingBonus = 50
        case .redoubled:
            overtrickRate = vulnerable ? 400 : 200
            doublingBonus = 100
        }
        return DuplicateScore(
            declarer: declarer,
            contractPoints: contract,
            overtrickPoints: difference * overtrickRate,
            partScoreOrGameBonus: bonus,
            slamBonus: slam,
            doublingBonus: doublingBonus
        )
    }

    private static func undertrickPenalty(_ down: Int, vulnerable: Bool, doubling: Doubling) -> Int {
        if doubling == .undoubled { return down * (vulnerable ? 100 : 50) }

        let doubled: Int
        if vulnerable {
            doubled = 200 + 300 * (down - 1)
        } else {
            doubled = 100 + 200 * min(down - 1, 2) + 300 * max(down - 3, 0)
        }
        return doubling == .redoubled ? 2 * doubled : doubled
    }
}

public extension BoardPlay {
    func score(level: Int, vulnerability: Vulnerability,
               doubling: Doubling = .undoubled) throws -> DuplicateScore {
        guard isComplete else { throw ScoringError.incompleteBoard }
        return try DuplicateScore.calculate(
            level: level, trump: trump, declarer: declarer, vulnerability: vulnerability,
            doubling: doubling, declarerTricks: declarerTricks
        )
    }
}
