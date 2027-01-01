/// Each auction ends with South to call. Only direct-seat natural actions here.
public enum CompetitiveAuction: Equatable, Sendable {
    case direct(Suit)                         // East opens
    case interference(opening: Suit, overcall: Suit) // North opens, East bids
    case advance(opening: Suit, overcall: Suit)      // West opens, North bids, East passes

    public var lastSuit: Suit {
        switch self {
        case .direct(let suit), .interference(_, let suit), .advance(_, let suit): suit
        }
    }
}

public struct CompetitiveAdvice: Sendable {
    public let auction: CompetitiveAuction
    public let vulnerability: Vulnerability
    public let recommended: ResponseBid
    public let alternative: ResponseBid?
    public let explanation: String
    public let choices: [ResponseBid]
    private let hand: Hand

    private struct Plan {
        let bid: ResponseBid
        let reason: String
        let alternative: ResponseBid?

        init(_ bid: ResponseBid, _ reason: String, alternative: ResponseBid? = nil) {
            self.bid = bid
            self.reason = reason
            self.alternative = alternative
        }
    }

    public init?(hand: Hand, auction: CompetitiveAuction, vulnerability: Vulnerability) {
        let plan: Plan?
        switch auction {
        case .direct(let opening):
            plan = Self.direct(hand, over: opening, vulnerable: vulnerability.includes(.south),
                               favourable: vulnerability == .eastWest)
        case .interference(let opening, let overcall):
            guard overcall.rawValue < opening.rawValue else { return nil }
            plan = Self.respond(hand, partner: opening, opponent: overcall)
        case .advance(let opening, let overcall):
            guard overcall.rawValue < opening.rawValue else { return nil }
            plan = Self.advance(hand, partner: overcall, opponent: opening)
        }
        let calls = ResponseBid.choices(over: .one(auction.lastSuit))
        guard let plan, calls.contains(plan.bid) else { return nil }
        self.hand = hand
        self.auction = auction
        self.vulnerability = vulnerability
        choices = calls
        recommended = plan.bid
        alternative = plan.alternative
        explanation = plan.reason
    }

    /// A simple stopper heuristic, including protected honours.
    static func hasStop(_ hand: Hand, in suit: Suit) -> Bool {
        let ranks = hand.ranks(in: suit)
        return ranks.contains(.ace) || (ranks.count >= 2 && ranks.contains(.king))
            || (ranks.count >= 3 && ranks.contains(.queen))
            || (ranks.count >= 4 && ranks.contains(.jack))
    }

    fileprivate static func simpleOvercall(_ hand: Hand, over suit: Suit, vulnerable: Bool) -> Suit? {
        guard let plan = direct(hand, over: suit, vulnerable: vulnerable),
              case .suit(1, let overcall) = plan.bid else { return nil }
        return overcall
    }

    private static func direct(_ hand: Hand, over opening: Suit, vulnerable: Bool,
                               favourable: Bool = false) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let stopped = hasStop(hand, in: opening)
        guard value.shape[0] <= 7, value.shape[1] < 5 else { return nil }
        if value.isBalanced && (16...18).contains(points) && stopped {
            return Plan(.noTrump(1), "Your balanced hand has \(points) points and a guard in \(opening.singular)s. A direct 1NT overcall shows 16–18 here, much stronger than our 12–14 opening.")
        }
        // Reserve strong hands and likely takeout doubles for the doubles lesson.
        let short = hand.ranks(in: opening).count <= 2
        guard points <= 16, !(points >= 12 && short && value.shape[0] <= 4) else { return nil }
        guard let holding = value.suits.first(where: { $0.suit != opening && $0.length >= 5 }) else {
            guard points <= 11 else { return nil }
            return Plan(.pass, "You have no five-card suit outside \(opening.singular)s and too few points for a direct 1NT overcall. Wait for another opportunity.")
        }
        let suit = holding.suit
        let cards = hand.ranks(in: suit)
        let top = cards.filter { $0.rawValue >= Rank.queen.rawValue }.count
        let honours = cards.filter { $0.rawValue >= Rank.jack.rawValue }.count
        let level = suit.rawValue < opening.rawValue ? 1 : 2
        let natural = ResponseBid.suit(level, suit)
        let detail = "You hold \(holding.length) \(suit.singular)s and \(points) points."
        if (6...9).contains(points) && holding.length == level + 5 && top >= 2 && value.shape[1] <= 3 {
            let jump = ResponseBid.suit(level + 1, suit)
            if !vulnerable || (points >= 8 && honours >= 3) {
                let caution = vulnerable ? " Your extra honour and upper-range strength justify the vulnerable jump." : ""
                return Plan(jump, detail + " You could bid \(natural.spoken), so \(jump.spoken) is a weak jump. It takes space away from the opponents." + caution,
                            alternative: level == 1 && points >= 8 ? natural : nil)
            }
            if level == 2 || points < 9 {
                let simple = level == 1 && points >= 7
                let note = simple ? " Your six cards and two top honours also make a simple one-level overcall reasonable." : ""
                return Plan(.pass, detail + " Vulnerable penalties are higher. Our weak jump needs at least eight points and three honours when vulnerable." + note,
                            alternative: simple ? natural : nil)
            }
            return Plan(natural, detail + " Compete cheaply. With only two honours, avoid the extra risk of a vulnerable jump.")
        }
        guard holding.length <= 6 else { return nil }
        let minimum = (level == 1 ? 8 : 10) + (vulnerable ? 1 : 0)
        let sound = level == 1 ? honours >= 2 && top >= 1 : top >= 2 || (holding.length == 6 && honours >= 2)
        if points >= minimum && sound {
            let risk = vulnerable ? " We require an extra point when vulnerable." : ""
            let cautious = vulnerable && level == 2 && points == minimum && holding.length == 5 && honours == 2
            let note = cautious ? " Passing is defensible at this minimum with only five cards and vulnerable penalties at stake." : ""
            return Plan(natural, detail + " Your suit has \(honours) honours from ace to jack. The cheapest legal bid is \(natural.spoken), meeting our \(minimum)-point minimum." + risk + note, alternative: cautious ? .pass : nil)
        }
        guard points <= 11 else { return nil }
        if points < minimum {
            if favourable && level == 2 && points == minimum - 1 && top >= 2 && honours >= 3 {
                return Plan(.pass, detail + " Our usual two-level minimum is ten. With three honours including two of the top three, and only the opponents vulnerable, a natural overcall also earns credit.",
                            alternative: natural)
            }
            let risk = vulnerable ? " The extra point reflects the risk of a vulnerable penalty." : ""
            return Plan(.pass, detail + " Our minimum for a natural overcall at this level is \(minimum)." + risk,
                        alternative: vulnerable && sound && points == minimum - 1 ? natural : nil)
        }
        return Plan(.pass, detail + " Your suit lacks the honours we want at this level. An overcall may also persuade partner to lead that suit.")
    }

    private static func respond(_ hand: Hand, partner: Suit, opponent: Suit) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let support = hand.ranks(in: partner).count
        guard points <= 12, value.shape[0] <= 6 else { return nil }
        if points < 6 && support < 4 {
            return Plan(.pass, "You have fewer than six points and no four-card fit. Partner has another chance to compete if West passes.")
        }
        if partner.major && support >= 4 && (6...9).contains(points) {
            return Plan(.suit(2, partner), "With \(support) \(partner.singular)s opposite at least four and \(points) points, show your fit immediately. East’s overcall leaves room for a simple raise.")
        }
        guard support < 4, points >= 6 else { return nil }
        if let suit = value.suits.first(where: { $0.suit.rawValue < opponent.rawValue && $0.length >= 5 }) {
            return Plan(.suit(1, suit.suit), "You can still show \(suit.length) \(suit.suit.singular)s at the one level. This natural response asks partner to bid again if West passes.")
        }
        // Avoid hands that could call for a negative double.
        let unbidMajor = value.suits.contains { $0.suit.major && $0.suit != partner && $0.suit != opponent && $0.length >= 4 }
        guard !unbidMajor else { return nil }
        if (8...9).contains(points), value.isBalanced, hasStop(hand, in: opponent) {
            return Plan(.noTrump(1), "Partner opened. With \(points) points, balanced shape and a guard in East’s \(opponent.singular)s, show a limited 1NT response.")
        }
        return nil
    }

    private static func advance(_ hand: Hand, partner: Suit, opponent: Suit) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let support = hand.ranks(in: partner).count
        guard points <= 12, value.shape[0] <= 5 else { return nil }
        if support >= 3 && points >= 10 {
            return Plan(.suit(2, opponent), "Partner’s overcall promises at least five \(partner.singular)s. With \(support) in support and \(points) points, bid the opponent’s suit to show a fit and invite game. This is an unassuming cue bid.")
        }
        if support == 3 && points >= 6 {
            return Plan(.suit(2, partner), "Your three \(partner.singular)s make at least eight trumps together. With \(points) points, raise partner once.")
        }
        if support <= 2 && points >= 9 && value.isBalanced && hasStop(hand, in: opponent) {
            return Plan(.noTrump(1), "Partner overcalled and may be weaker than an opening bidder. With \(points) points, no known fit and a guard in \(opponent.singular)s, respond 1NT in our 9–12 range.")
        }
        guard points <= 7, support <= 2 else { return nil }
        return Plan(.pass, "Partner’s natural overcall is not forcing. With \(points) points and only \(support) in support, you can pass.")
    }

    public func feedback(for bid: ResponseBid) -> String {
        if bid == recommended { return explanation }
        if bid == alternative { return "Your bid is a reasonable alternative. " + explanation }
        let reason: String
        switch (auction, bid) {
        case (.direct(let suit), .noTrump(1)):
            reason = Self.hasStop(hand, in: suit)
                ? "A direct 1NT needs a balanced 16–18 as well as a guard."
                : "You lack a guard in the opening suit, \(suit.singular)s."
        case (.direct(let opening), .suit(_, let suit)) where suit == opening:
            reason = "Bidding their suit is a cue bid. It does not show a natural suit here."
        case (.direct(_), .suit(_, let suit)) where hand.ranks(in: suit).count < 5:
            reason = "A natural overcall needs at least five cards in your suit."
        case (.interference(_, let opponent), .noTrump(1)), (.advance(let opponent, _), .noTrump(1)):
            reason = Self.hasStop(hand, in: opponent)
                ? "A guard alone does not determine your response. Check your points and fit too."
                : "A no-trump response here needs protection in \(opponent.singular)s."
        default: return explanation
        }
        return reason + " " + explanation
    }
}

public struct CompetitivePractice: Sendable {
    public let hand: Hand
    public let advice: CompetitiveAdvice
    public private(set) var answer: ResponseBid?

    public init?(deal: Deal, vulnerability: Vulnerability) {
        guard let opener = OpeningAdvice(deal[deal.dealer]), case .one(let suit) = opener.recommended else { return nil }
        let auction: CompetitiveAuction
        switch deal.dealer {
        case .east: auction = .direct(suit)
        case .north, .west:
            let seat = deal.dealer.next
            guard let overcall = CompetitiveAdvice.simpleOvercall(
                deal[seat], over: suit, vulnerable: vulnerability.includes(seat)
            ) else { return nil }
            auction = deal.dealer == .north ? .interference(opening: suit, overcall: overcall)
                                           : .advance(opening: suit, overcall: overcall)
        case .south: return nil
        }
        let south = deal[.south]
        guard let advice = CompetitiveAdvice(hand: south, auction: auction, vulnerability: vulnerability) else { return nil }
        hand = south
        self.advice = advice
    }

    public static func deal() -> CompetitivePractice {
        while true {
            let risk = Vulnerability.allCases.randomElement() ?? .neither
            // Auctions needing two qualifying hands occur less often. Sample them more frequently.
            let dealer: Seat = Int.random(in: 0..<10) == 0 ? .east : (Bool.random() ? .north : .west)
            if let round = CompetitivePractice(deal: Deal.random(dealer: dealer), vulnerability: risk) {
                if round.advice.recommended != .pass || Int.random(in: 0..<3) == 0 { return round }
            }
        }
    }

    public mutating func choose(_ bid: ResponseBid) {
        guard answer == nil, advice.choices.contains(bid) else { return }
        answer = bid
    }

    public mutating func retry() { answer = nil }
}
