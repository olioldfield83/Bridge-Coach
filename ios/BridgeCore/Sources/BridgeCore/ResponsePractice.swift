/// First response after North opens and East passes. No doubles are legal here.
public enum ResponseBid: Hashable, Sendable {
    case pass
    case suit(Int, Suit)
    case noTrump(Int)

    public var title: String {
        switch self {
        case .pass: "Pass"
        case .suit(let level, let suit): "\(level)" + suit.sign
        case .noTrump(let level): "\(level)NT"
        }
    }

    public var spoken: String {
        switch self {
        case .pass: "Pass"
        case .suit(let level, let suit): "\(level) " + suit.singular + (level == 1 ? "" : "s")
        case .noTrump(let level): "\(level) no trump" + (level == 1 ? "" : "s")
        }
    }

    // Keep the same options for every hand facing a particular opening.
    public static func choices(over opening: OpeningBid) -> [ResponseBid] {
        let partnerBid: ResponseBid
        switch opening {
        case .pass: return []
        case .one(let suit): partnerBid = .suit(1, suit)
        case .oneNT: partnerBid = .noTrump(1)
        case .two(let suit): partnerBid = .suit(2, suit)
        case .twoNT: partnerBid = .noTrump(2)
        }
        var bids: [ResponseBid] = []
        for level in 1...3 {
            for suit in Suit.allCases.reversed() { bids.append(.suit(level, suit)) }
            bids.append(.noTrump(level))
        }
        if opening == .two(.diamonds) { bids.append(.suit(4, .diamonds)) }
        bids += [.suit(4, .hearts), .suit(4, .spades)]
        guard let index = bids.firstIndex(of: partnerBid) else { return [] }
        return Array(bids.dropFirst(index + 1)) + [.pass]
    }
}

public struct ResponseAdvice: Sendable {
    public let recommended: ResponseBid
    public private(set) var alternative: ResponseBid? = nil
    public let explanation: String
    public let evaluation: HandEvaluation
    public let opening: OpeningBid

    /// Return nil for auctions requiring agreements outside this introductory drill.
    public init?(opening: OpeningBid, hand: Hand) {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let suits = value.suits
        let majors = suits.filter { $0.suit.major }
        let longestMajor = max(majors[0].length, majors[1].length)
        let fourMajor = majors.contains { $0.length == 4 }
        self.opening = opening
        evaluation = value

        switch opening {
        case .pass:
            return nil
        case .oneNT:
            guard points <= 15 else { return nil }
            let range = "\(points + 12)–\(points + 14)"
            if longestMajor >= 5 {
                guard longestMajor <= 6, !fourMajor, value.shape[1] <= 3,
                      let major = majors.first(where: { $0.length == longestMajor }) else { return nil }
                if points <= 10 {
                    recommended = .suit(2, major.suit)
                    explanation = "Your side has \(range) points. With \(longestMajor) \(major.suit.singular)s, use a natural weak takeout. Partner should pass. We play no transfers."
                } else if points >= 13 {
                    recommended = .suit(longestMajor == 6 ? 4 : 3, major.suit)
                    explanation = "With \(range) points together, bid game or force to it. " +
                        (longestMajor == 6
                            ? "Six cards opposite a balanced hand guarantee an eight-card fit."
                            : "Show five cards at the three level. Partner can choose between your major and 3NT.")
                } else { return nil }
            } else if fourMajor && points >= 11 {
                recommended = .suit(2, .clubs)
                explanation = "You have \(range) points together and a four-card major. Use Stayman to look for a four-four fit before deciding on no trumps. Two clubs here asks a question."
            } else if points <= 10 && value.shape[0] >= 6 {
                guard value.shape[0] == 6, value.suits[Suit.diamonds.rawValue].length == 6 else { return nil }
                recommended = .suit(2, .diamonds)
                explanation = "With six diamonds and \(range) combined points, sign off in diamonds. Two diamonds is natural in this partnership."
            } else {
                guard value.isBalanced else { return nil }
                if points <= 10 {
                    recommended = .pass
                    explanation = "Even with partner’s maximum you have only \(points + 14) points together. There is no long major to escape to."
                } else if points <= 12 {
                    recommended = .noTrump(2)
                    explanation = "Your combined \(range) points could be enough for game. Invite partner to bid 3NT with a suitable maximum."
                } else {
                    recommended = .noTrump(3)
                    explanation = "You have \(range) points together and no four-card major to investigate. Bid the no-trump game."
                }
            }
        case .one(let suit):
            guard points <= 15, value.shape[0] <= 6 else { return nil }
            let support = suits[suit.rawValue].length
            if points < 6 {
                guard support < 5 else { return nil }
                recommended = .pass
                explanation = "Your \(points) points fall below our usual six for a response. Partner’s one-level opening can be passed."
            } else if suit.major && support >= 4 {
                let level = points <= 9 ? 2 : (points <= 12 ? 3 : 4)
                recommended = .suit(level, suit)
                let action = level == 2 ? "make a simple raise" : (level == 3 ? "invite game" : "bid game")
                let fit = "You hold \(support) \(suit.singular)s opposite at least four. With \(points) points our usual action is to \(action)."
                // Once trumps are agreed, allow one extra level for genuine
                // ruffing potential near a boundary. Keep the HCP bid valid.
                let losers = value.losingTrickCount
                let upgrade = ((8...9).contains(points) && losers <= 8)
                    || ((11...12).contains(points) && losers <= 7)
                if upgrade && value.shape[3] <= 1 && suits[suit.rawValue].highCardPoints >= 3 {
                    let higher = ResponseBid.suit(level + 1, suit)
                    alternative = higher
                    explanation = fit + " Your short side suit can provide ruffs. With trump honours and \(losers) basic losers, \(higher.spoken) also earns credit."
                } else {
                    explanation = fit
                }
            } else {
                // Prefer a major at the one level over a two-level minor below game strength.
                let options = suits.filter { holding in
                    let candidate = holding.suit
                    guard candidate != suit, holding.length >= 4 else { return false }
                    if candidate.rawValue < suit.rawValue { return true }
                    if suit == .spades && candidate == .hearts && holding.length < 5 { return false }
                    return points >= 10
                }
                let canShowMajor = options.contains { $0.suit.major && $0.suit.rawValue < suit.rawValue }
                let ordered = options.filter {
                    points >= 13 || !canShowMajor || $0.suit.rawValue < suit.rawValue
                }.sorted { lhs, rhs in
                    if lhs.length != rhs.length { return lhs.length > rhs.length }
                    if lhs.length >= 5 { return lhs.suit.rawValue < rhs.suit.rawValue }
                    let left = lhs.suit.rawValue < suit.rawValue
                    let right = rhs.suit.rawValue < suit.rawValue
                    if left != right { return left }
                    return lhs.suit.rawValue > rhs.suit.rawValue
                }
                if let best = ordered.first {
                    let level = best.suit.rawValue < suit.rawValue ? 1 : 2
                    recommended = .suit(level, best.suit)
                    explanation = "Show your \(best.length) \(best.suit.singular)s. " +
                        (level == 1 ? "A new suit at the one level needs at least six points and keeps the bidding low."
                         : "With \(points) points you can change suit at the two level.") +
                        " If West passes, partner must bid again."
                } else if !suit.major && support >= 4 && points <= 12 {
                    recommended = .suit(points <= 9 ? 2 : 3, suit)
                    explanation = "You have \(support) cards in partner’s minor and no new suit to show cheaply. " +
                        (points <= 9 ? "Make a simple raise with 6–9 points." : "A jump raise with 10–12 points invites game.")
                } else if points <= 9 && (value.isBalanced || support < 3) {
                    recommended = .noTrump(1)
                    explanation = "You have enough to respond but no suitable one-level suit or four-card fit. Use 1NT as a limited response. A new suit at the two level needs more strength in this drill."
                } else { return nil }
            }
        case .two(.clubs):
            recommended = .suit(2, .diamonds)
            explanation = "Partner’s artificial strong opening is forcing. Our agreement uses two diamonds as a waiting bid on every hand. It says nothing about your diamonds and lets partner describe their strength and shape."
        case .two(let suit):
            let support = suits[suit.rawValue].length
            guard points <= 9, support <= 4, value.shape[0] <= 5 else { return nil }
            if support >= 3 {
                recommended = .suit(support, suit)
                explanation = "Partner shows six \(suit.singular)s. Your \(support) give you \(6 + support) trumps together. With a weak hand, raise to that many tricks to make it harder for the opponents to enter."
            } else {
                recommended = .pass
                explanation = "Partner’s weak two shows six cards and 5–9 points. With only \(support) in support and \(points) points, leave partner in the six-card suit."
            }
        case .twoNT:
            guard value.isBalanced, points <= 9, longestMajor <= 4 else { return nil }
            guard !(3...4).contains(points) else { return nil }
            if points < 3 {
                recommended = .pass
                explanation = "Even opposite 22 points, your side has at most \(22 + points). That falls short of our 25-point game target."
            } else if fourMajor {
                recommended = .suit(3, .clubs)
                explanation = "Partner shows 20–22 balanced. Use three clubs as Stayman to look for a four-four major fit before choosing game."
            } else {
                recommended = .noTrump(3)
                explanation = "Opposite 20–22, your combined minimum is \(20 + points). With no four-card major to explore, choose 3NT."
            }
        }
    }

    public func feedback(for bid: ResponseBid) -> String {
        if bid == recommended { return explanation }
        if bid == alternative { return "Good alternative. " + explanation }
        let reason: String
        switch (opening, bid) {
        case (.oneNT, .noTrump(let level)):
            reason = "With \(evaluation.highCardPoints) points opposite 12–14, check for a major fit and count your combined points before choosing \(level)NT."
        case (.oneNT, .suit(2, .clubs)):
            reason = "Stayman here needs a four-card major and at least invitational strength."
        case (.oneNT, .suit(2, let suit)):
            reason = "Two \(suit.singular)s is a natural sign-off here. You hold \(evaluation.suits[suit.rawValue].length) cards in that suit."
        case (.one(.spades), .suit(2, .hearts)) where evaluation.suits[Suit.hearts.rawValue].length < 5:
            reason = "Two hearts over one spade promises at least five hearts."
        case (.one(let suit), .suit(_, let choice)) where suit == choice:
            reason = "A direct raise describes both support and strength. You have \(evaluation.suits[suit.rawValue].length) trumps and \(evaluation.highCardPoints) points."
        case (.one(_), .suit(let level, let suit)) where evaluation.suits[suit.rawValue].length < 4 && level <= 2:
            reason = "You hold only \(evaluation.suits[suit.rawValue].length) \(suit.singular)s. A natural new suit requires at least four cards."
        case (.one(_), .suit(2, _)) where evaluation.highCardPoints < 10:
            reason = "This drill requires ten points for a new suit at the two level."
        case (.one(_), .noTrump(1)):
            reason = "A 1NT response is limited to 6–9 points and can hide a fit."
        default:
            reason = "Reconsider what partner’s opening promises before choosing \(bid.spoken)."
        }
        return reason + " " + explanation
    }
}

public struct ResponsePractice: Sendable {
    public let hand: Hand
    public let advice: ResponseAdvice
    public private(set) var answer: ResponseBid?

    public init?(deal: Deal) {
        guard deal.dealer == .north, let opener = OpeningAdvice(deal[.north]),
              let response = ResponseAdvice(opening: opener.recommended, hand: deal[.south]) else { return nil }
        hand = deal[.south]
        advice = response
    }

    public static func deal() -> ResponsePractice {
        while true {
            if let round = ResponsePractice(deal: Deal.random(dealer: .north)) { return round }
        }
    }

    public mutating func choose(_ bid: ResponseBid) {
        guard answer == nil, ResponseBid.choices(over: advice.opening).contains(bid) else { return }
        answer = bid
    }

    public mutating func retry() { answer = nil }
}
