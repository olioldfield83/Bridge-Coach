public enum OpeningBid: Hashable, Sendable {
    case pass
    case one(Suit)
    case oneNT
    case two(Suit)
    case twoNT

    public static let choices: [OpeningBid] = [
        .pass, .one(.clubs), .one(.diamonds), .one(.hearts), .one(.spades), .oneNT,
        .two(.clubs), .two(.diamonds), .two(.hearts), .two(.spades), .twoNT
    ]

    public var title: String {
        switch self {
        case .pass: "Pass"
        case .oneNT: "1NT"
        case .twoNT: "2NT"
        case .one(let suit): "1" + suit.sign
        case .two(let suit): "2" + suit.sign
        }
    }

    public var spoken: String {
        switch self {
        case .pass: "Pass"
        case .oneNT: "One no trump"
        case .twoNT: "Two no trumps"
        case .one(let suit): "One " + suit.singular
        case .two(let suit): "Two " + suit.singular + "s"
        }
    }
}

extension Suit {
    var sign: String {
        switch self {
        case .spades: "♠"
        case .hearts: "♥"
        case .diamonds: "♦"
        case .clubs: "♣"
        }
    }

    var singular: String {
        switch self {
        case .spades: "spade"
        case .hearts: "heart"
        case .diamonds: "diamond"
        case .clubs: "club"
        }
    }

    var major: Bool { self == .spades || self == .hearts }
}

/// South deals at love all. Nil means the hand needs a wider range of agreements.
public struct OpeningAdvice: Sendable {
    public let recommended: OpeningBid
    public let alternative: OpeningBid?
    public let explanation: String
    public let evaluation: HandEvaluation

    public init?(_ hand: Hand) {
        let value = HandEvaluation(hand)
        evaluation = value
        let points = value.highCardPoints
        let shape = value.shape
        let suits = value.suits.sorted {
            if $0.length != $1.length { return $0.length > $1.length }
            return $0.suit.rawValue < $1.suit.rawValue
        }
        let first = suits[0].suit
        let ranks = hand.ranks(in: first)
        let honours = ranks.filter { $0.rawValue >= Rank.queen.rawValue }.count
        let fiveMajor = first.major && shape[0] == 5
        var other: OpeningBid? = nil
        var reason: String

        // Skip long pre-empts and very strong distributional hands in this drill.
        guard shape[0] <= 6,
              value.isBalanced || (points < 20 && value.losingTrickCount > 4) else { return nil }

        if points >= 23 {
            recommended = .two(.clubs)
            reason = "With 23 or more points and a balanced hand, start with the strong artificial two clubs. You can show no trumps on the next round."
        } else if points >= 20 {
            recommended = .twoNT
            reason = "Your balanced hand fits the 20–22 point range. Opening two no trumps tells partner both your strength and shape."
        } else if value.isBalanced && (12...14).contains(points) && (!fiveMajor || honours == 0) {
            recommended = .oneNT
            reason = "A balanced hand with 12–14 points fits the weak no trump."
            if fiveMajor {
                other = .one(first)
                reason += " With no ace, king or queen in your five-card major, we prefer to show the point range. Showing the major first is also reasonable."
            }
        } else if points < 12 && shape[0] == 6 && !value.meetsRuleOf20 {
            guard (5...9).contains(points), first != .clubs, honours >= 2,
                  shape[1] <= 3 else { return nil }
            recommended = .two(first)
            reason = "Your six \(first.singular)s include at least two of the top three honours. With 5–9 points and no other four-card suit, a weak two describes the hand and takes bidding space away from the opponents."
        } else {
            let total = value.ruleOf20
            // Where several suits tie for second, use the stronger holding.
            let second = suits.dropFirst().filter { $0.length == shape[1] }
                .map(\.highCardPoints).max() ?? 0
            let concentrated = (suits[0].highCardPoints + second) * 2 > points
            // Keep the displayed HCP intact. A bare queen or jack may
            // contribute little when the opening depends on exactly 20.
            let fragile = total == 20 && suits.contains {
                $0.length == 1 && (1...2).contains($0.highCardPoints)
            }
            let calculation = "\(points) + \(shape[0]) + \(shape[1]) = \(total)"
            if points < 12 && (points < 9 || total < 20 || !concentrated || fragile) {
                recommended = .pass
                reason = "You have fewer than 12 points."
                if total < 20 {
                    reason += " Adding the two longest suits gives \(calculation), short of the Rule of 20."
                } else if fragile {
                    reason += " The Rule of 20 gives \(calculation). A singleton queen or jack may win no trick. Pass is safer, although opening the long suit is reasonable."
                    other = .one(first)
                } else {
                    reason += " The Rule of 20 gives \(calculation), but at least half your points lie outside the two longest suits. We prefer caution here."
                    other = .one(first)
                }
            } else {
                let suit: Suit
                if shape == [4, 4, 4, 1] {
                    let short = suits[3].suit
                    switch short {
                    case .spades, .hearts: suit = .diamonds
                    case .diamonds: suit = .clubs
                    case .clubs: suit = .hearts
                    }
                    reason = "With three four-card suits and a singleton \(short.singular), our agreement starts with \(suit.singular)s to plan the rebid."
                } else if shape[0] == 4 && first == .spades && suits[1].suit == .hearts && shape[1] == 4 {
                    suit = .hearts
                    reason = "With four cards in both majors, start with hearts. Partner can still show spades at the one level."
                } else {
                    suit = first
                    reason = shape[0] == shape[1]
                        ? "The longest suits are tied. Open the higher-ranking suit, \(suit.singular)s, so you can show the lower one economically."
                        : "Start with your longest suit, \(suit.singular)s. You hold \(shape[0]) cards there."
                }
                recommended = .one(suit)
                if points < 12 {
                    other = .pass
                    reason = "The Rule of 20 gives \(calculation). Most points are in your two longest suits, so we favour opening this borderline hand. " + reason
                } else if value.isBalanced && points <= 14 {
                    other = .oneNT
                    reason += " We show a five-card major containing a top honour before considering no trumps. Some partnerships prefer 1NT."
                } else if value.isBalanced {
                    reason += " With 15–19 points, plan to rebid no trumps if partner responds and no fit emerges."
                }
            }
        }
        alternative = other
        explanation = reason
    }

    public func feedback(for bid: OpeningBid) -> String {
        if bid == recommended { return explanation }
        if bid == alternative { return "Your choice is a reasonable alternative. " + explanation }
        let message: String
        switch bid {
        case .pass:
            message = "Passing would miss a chance to describe this hand."
        case .oneNT, .twoNT:
            let range = bid == .oneNT ? "12–14" : "20–22"
            message = evaluation.isBalanced
                ? "Your \(evaluation.highCardPoints) points fall outside the \(range) range for this bid."
                : "We need a balanced hand and \(range) points for this no-trump opening."
        case .two(.clubs):
            message = "Two clubs is reserved for exceptionally strong hands, regardless of club length."
        case .two(let suit):
            message = "A weak two here needs 5–9 points and six good \(suit.singular)s. You have \(evaluation.highCardPoints) points and \(evaluation.suits[suit.rawValue].length) cards in that suit."
        case .one(let suit):
            let count = evaluation.suits[suit.rawValue].length
            message = count < 4
                ? "You need at least four \(suit.singular)s to open that suit. You hold \(count)."
                : "You have enough \(suit.singular)s for a natural bid, but also consider the strength and shape of the whole hand."
        }
        return message + " " + explanation
    }
}

public struct OpeningPractice: Sendable {
    public let hand: Hand
    public let advice: OpeningAdvice
    public private(set) var answer: OpeningBid?

    public init?(_ hand: Hand) {
        guard let advice = OpeningAdvice(hand) else { return nil }
        self.hand = hand
        self.advice = advice
    }

    public static func deal() -> OpeningPractice {
        // Ordinary deals produce many passes. In mixed practice, keep some
        // passes but give learners more chances to compare active openings.
        for _ in 0..<32 {
            guard let exercise = OpeningPractice(Deal.random(dealer: .south)[.south]) else { continue }
            if exercise.advice.recommended != .pass || Int.random(in: 0..<3) == 0 {
                return exercise
            }
        }
        // A valid balanced hand from the ordered deck bounds the work per deal.
        return OpeningPractice(Deck().deal(dealer: .south)[.south])!
    }

    public mutating func choose(_ bid: OpeningBid) {
        guard answer == nil else { return }
        answer = bid
    }

    public mutating func retry() { answer = nil }
}
