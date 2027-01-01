/// An uncontested auction. The recommendation uses only opener's cards
/// and the meaning of partner's response, never partner's actual holdings.
public struct RebidAdvice: Sendable {
    public let opening: OpeningBid
    public let response: ResponseBid
    public let recommended: ResponseBid
    public let alternative: ResponseBid?
    public let explanation: String
    public let choices: [ResponseBid]

    private struct Plan {
        let call: ResponseBid
        let reason: String
        let alternative: ResponseBid?

        init(_ call: ResponseBid, _ reason: String, alternative: ResponseBid? = nil) {
            self.call = call
            self.reason = reason
            self.alternative = alternative
        }
    }

    public init?(hand: Hand, response: ResponseBid) {
        guard let start = OpeningAdvice(hand) else { return nil }
        self.init(start: start, response: response)
    }

    fileprivate init?(start: OpeningAdvice, response: ResponseBid) {
        let bid = start.recommended
        guard response != .pass, ResponseBid.choices(over: bid).contains(response) else { return nil }
        let value = start.evaluation
        let plan: Plan?
        switch (bid, response) {
        case (.oneNT, .suit(2, .clubs)), (.twoNT, .suit(3, .clubs)):
            let level = bid == .oneNT ? 2 : 3
            let hearts = value.suits[Suit.hearts.rawValue].length
            let spades = value.suits[Suit.spades.rawValue].length
            if hearts >= 4 {
                plan = Plan(.suit(level, .hearts), "Partner’s clubs ask about majors. Show your \(hearts) hearts first, even if you also hold four spades.")
            } else if spades >= 4 {
                plan = Plan(.suit(level, .spades), "Partner is using Stayman. Show your \(spades) spades. You have fewer than four hearts.")
            } else {
                plan = Plan(.suit(level, .diamonds), "Neither major has four cards. Answer Stayman in diamonds to deny a major. Your diamond length is irrelevant.")
            }
        case (.oneNT, .suit(2, let suit)):
            plan = Plan(.pass, "Partner’s \(suit.singular)s are a natural weak takeout. We play no transfers, so leave partner in the chosen suit.")
        case (.oneNT, .noTrump(2)):
            let points = value.highCardPoints
            if points == 14 {
                plan = Plan(.noTrump(3), "Partner invites with 11–12 points. Your maximum gives at least 25 together. Accept the invitation.")
            } else {
                let judgement = points == 13 ? " With a useful five-card suit or good intermediate cards, accepting on 13 is reasonable too." : ""
                plan = Plan(.pass, "Partner invites with 11–12 points. Together you have \(points + 11)–\(points + 12). Our default is to accept with 14." + judgement,
                            alternative: points == 13 ? .noTrump(3) : nil)
            }
        case (.oneNT, .suit(3, let suit)) where suit.major:
            let count = value.suits[suit.rawValue].length
            plan = count >= 3
                ? Plan(.suit(4, suit), "Partner promises five \(suit.singular)s and game values. Your \(count) cards give at least eight trumps. Choose game in the major.")
                : Plan(.noTrump(3), "Partner shows five \(suit.singular)s and game values. Your doubleton makes only seven between you. Choose the no-trump game.")
        case (.two(.clubs), .suit(2, .diamonds)):
            guard value.highCardPoints <= 27 else { return nil }
            let level = value.highCardPoints <= 24 ? 2 : 3
            let range = level == 2 ? "23–24" : "25–27"
            plan = Plan(.noTrump(level), "Two diamonds is a waiting bid. Show your balanced \(range) points in no trumps.")
        case (.one(let first), _):
            plan = Self.afterSuit(first, response, value)
        default:
            return nil
        }
        let options = Self.options(after: response)
        guard let plan, options.contains(plan.call) else { return nil }
        opening = bid
        self.response = response
        recommended = plan.call
        alternative = plan.alternative
        explanation = plan.reason
        choices = options
    }

    private static func options(after response: ResponseBid) -> [ResponseBid] {
        var bids: [ResponseBid] = []
        for level in 1...4 {
            for suit in Suit.allCases.reversed() { bids.append(.suit(level, suit)) }
            if level < 4 { bids.append(.noTrump(level)) }
        }
        guard let index = bids.firstIndex(of: response) else { return [] }
        return Array(bids.dropFirst(index + 1)) + [.pass]
    }

    private static func afterSuit(_ first: Suit, _ response: ResponseBid,
                                  _ value: HandEvaluation) -> Plan? {
        let points = value.highCardPoints
        let length = value.suits[first.rawValue].length
        guard value.shape != [4, 4, 4, 1] else { return nil }

        switch response {
        case .suit(let level, let suit) where first == suit:
            return afterRaise(first, level, value)
        case .noTrump(1):
            if value.isBalanced {
                switch points {
                case ...15: return Plan(.pass, "Partner has 6–9 points. Even facing nine, you have at most \(points + 9). Leave the contract in 1NT.")
                case 16...18: return Plan(.noTrump(2), "Partner has 6–9 points. Your combined \(points + 6)–\(points + 9) points make game possible. Invite with 2NT.")
                default: return Plan(.noTrump(3), "Partner’s minimum of six brings you to 25. With a balanced hand, bid game in no trumps.")
                }
            }
            guard points <= 15 else { return nil }
            return describeShape(first, response, value)
        case .suit(let level, let suit):
            // Only natural, non-jump changes of suit from our response trainer.
            let cheapest = suit.rawValue < first.rawValue ? 1 : 2
            guard level == cheapest else { return nil }
            let promised = first == .spades && suit == .hearts ? 5 : 4
            let support = value.suits[suit.rawValue].length
            if suit.major && support + promised >= 8 {
                let game = points >= 19 || (level == 2 && points >= 15)
                let raise = game ? 4 : (points >= 16 || level == 2 ? 3 : 2)
                let aim = game ? "Bid game opposite partner’s minimum." :
                    (raise == 3 && level == 1 ? "Jump to invite game." : "Support at the lowest available level.")
                return Plan(.suit(raise, suit), "Partner promises at least \(promised) \(suit.singular)s. Your \(support) give a fit of at least \(support + promised). \(aim)")
            }
            if value.isBalanced && points >= 15 {
                let target: Int
                let range: String
                if level == 2 {
                    target = points >= 17 ? 3 : 2
                    range = points >= 17 ? "17–19" : "15–16"
                } else {
                    target = points == 19 ? 3 : (points >= 17 ? 2 : 1)
                    range = points == 19 ? "19" : (points >= 17 ? "17–18" : "15–16")
                }
                return Plan(.noTrump(target), "You have \(points) points, balanced shape and no known major fit. After a response at the \(level) level, \(target)NT shows \(range) points in our agreement.")
            }
            guard length >= 5, !(support >= 4 && !suit.major) else { return nil }
            return describeShape(first, response, value)
        default: return nil
        }
    }

    private static func afterRaise(_ first: Suit, _ level: Int, _ value: HandEvaluation) -> Plan? {
        guard level == 2 || level == 3 else { return nil }
        let points = value.highCardPoints
        let maximum = level == 2 ? 9 : 12
        if !first.major {
            guard points + maximum < 25, value.losingTrickCount >= 7 else { return nil }
            return Plan(.pass, "Partner’s raise is limited to \(maximum) points. Even at the top of that range you have only \(points + maximum) together. Settle for the minor part-score.")
        }
        let strength: String
        let accept: Bool
        let invite: Bool
        if value.isBalanced {
            strength = "Your balanced hand has \(points) points."
            accept = points >= (level == 2 ? 19 : 15)
            invite = points >= 16
        } else {
            let losers = value.losingTrickCount
            strength = "Now that you have a fit, count your \(losers) losers. Fewer losers give you more playing strength."
            accept = losers <= (level == 2 ? 5 : 6)
            invite = losers == 6
        }
        let context = (level == 2 ? "Partner shows 6–9 points. " : "Partner invites with 10–12 points. ") + strength
        if accept { return Plan(.suit(4, first), context + " Bid game in your agreed major.") }
        if level == 2 && invite { return Plan(.suit(3, first), context + " Invite partner to bid game with a maximum.") }
        return Plan(.pass, context + " Partner’s raise is not forcing. Stop here.")
    }

    private static func describeShape(_ first: Suit, _ response: ResponseBid,
                                      _ value: HandEvaluation) -> Plan? {
        let points = value.highCardPoints
        let length = value.suits[first.rawValue].length
        let bids = options(after: response)
        guard length >= 5, points <= 18,
              let barrier = bids.firstIndex(of: .suit(2, first)) else { return nil }
        let second = value.suits.first { holding in
            guard holding.suit != first, holding.length >= 4 else { return false }
            if case .suit(_, let named) = response { return named != holding.suit }
            return true
        }
        if let second, let index = bids.firstIndex(where: {
            if case .suit(_, let suit) = $0 { return suit == second.suit }
            return false
        }) {
            let description = "You have \(length) \(first.singular)s and \(second.length) \(second.suit.singular)s."
            if index < barrier {
                return Plan(bids[index], description + " Show the second suit economically. Partner can still return to your first suit at the two level.")
            }
            guard case .suit(2, _) = bids[index] else { return nil }
            if points >= 16 {
                return Plan(bids[index], description + " This reverse forces partner to the three level to prefer your first suit. Your \(points) points meet our 16-point threshold.")
            }
            return Plan(.suit(2, first), description + " Showing the second suit would be a reverse. With fewer than 16 points, repeat your first suit instead.")
        }
        if points >= 16 {
            guard length == 6, value.suits[first.rawValue].highCardPoints >= 6 else { return nil }
            return Plan(.suit(3, first), "With \(points) points and a strong six-card suit, jump to show extra playing strength.")
        }
        return Plan(.suit(2, first), "You have \(length) \(first.singular)s and no other four-card suit to introduce. Repeat your first suit at the lowest level.")
    }

    public func feedback(for bid: ResponseBid) -> String {
        if bid == recommended { return explanation }
        if bid == alternative { return "A reasonable judgement with a middle-range hand. " + explanation }
        if bid == .pass && recommended != .pass {
            switch (opening, response) {
            case (.one(let first), .suit(_, let other)) where first != other:
                return "Partner’s change of suit is forcing for one round. " + explanation
            case (.oneNT, .suit(2, .clubs)), (.twoNT, .suit(3, .clubs)):
                return "Stayman asks you to reply, even with a minimum. " + explanation
            default: break
            }
        }
        switch (opening, response, bid) {
        case (.oneNT, .suit(2, let suit), _) where suit != .clubs:
            return "Partner has already chosen the contract. " + explanation
        case (.oneNT, .noTrump(2), .suit(_, _)):
            return "An invitation in no trumps asks you to judge strength. " + explanation
        case (.one(let first), .suit(_, let suit), .noTrump(_)) where suit.major && first != suit:
            if case .suit(_, let agreed) = recommended, agreed == suit {
                return "No trumps would hide your known major fit. " + explanation
            }
        case (.one(let first), _, .suit(_, let suit)) where first == suit:
            if case .noTrump(_) = recommended {
                return "Repeating your opening suit would hide your balanced shape. " + explanation
            }
        case (.two(.clubs), .suit(2, .diamonds), .suit(_, .diamonds)):
            return "Partner has not promised a diamond fit. " + explanation
        default: break
        }
        return explanation
    }
}

public struct RebidPractice: Sendable {
    public let hand: Hand
    public let advice: RebidAdvice
    public private(set) var answer: ResponseBid?

    public init?(deal: Deal) {
        guard deal.dealer == .south, let opener = OpeningAdvice(deal[.south]),
              let partner = ResponseAdvice(opening: opener.recommended, hand: deal[.north]),
              let advice = RebidAdvice(start: opener, response: partner.recommended) else { return nil }
        self.advice = advice
        hand = deal[.south]
    }

    public static func deal() -> RebidPractice {
        while true {
            if let round = RebidPractice(deal: Deal.random(dealer: .south)) { return round }
        }
    }

    public mutating func choose(_ bid: ResponseBid) {
        guard answer == nil, advice.choices.contains(bid) else { return }
        answer = bid
    }

    public mutating func retry() { answer = nil }
}
