/// Keep double out of auctions where it would be illegal.
public enum TakeoutCall: Hashable, Sendable {
    case double
    case bid(ResponseBid)

    public static var pass: Self { .bid(.pass) }

    public var title: String {
        switch self {
        case .double: "X"
        case .bid(let call): call.title
        }
    }

    public var spoken: String {
        switch self {
        case .double: "Double"
        case .bid(let call): call.spoken
        }
    }
}

public enum TakeoutAuction: Equatable, Sendable {
    case direct(Suit)
    case balancing(Suit)
    case interference(opening: Suit, east: AuctionCall)
    case afterPartnerDouble(Suit)
    case rebid(opening: Suit, reply: ResponseBid)
}

public struct TakeoutAdvice: Sendable {
    public let auction: TakeoutAuction
    public let vulnerability: Vulnerability
    public let recommended: TakeoutCall
    public let alternative: TakeoutCall?
    public let explanation: String
    public let choices: [TakeoutCall]

    struct Plan {
        let call: TakeoutCall
        let reason: String
        var alternative: TakeoutCall? = nil
    }

    public init?(hand: Hand, auction: TakeoutAuction, vulnerability: Vulnerability) {
        let plan: Plan?
        let options: [TakeoutCall]
        switch auction {
        case .direct(let suit):
            plan = Self.direct(hand, over: suit, risk: vulnerability)
            options = [.double] + ResponseBid.choices(over: .one(suit)).map(TakeoutCall.bid)
        case .balancing(let suit):
            plan = Self.balance(hand, over: suit, risk: vulnerability)
            options = [.double] + ResponseBid.choices(over: .one(suit)).map(TakeoutCall.bid)
        case .interference(let suit, let east):
            var table = Auction(dealer: .west)
            guard table.make(.bid(1, suit), by: .west), table.make(.double, by: .north),
                  table.make(east, by: .east) else { return nil }
            plan = Self.freeResponse(hand, over: suit, east: east)
            let legal = table.legalCalls
            options = ([TakeoutCall.double] + ResponseBid.choices(over: .one(suit)).map(TakeoutCall.bid)).filter {
                switch $0 {
                case .double: legal.contains(.double)
                case .bid(let bid): legal.contains(AuctionCall(bid))
                }
            }
        case .afterPartnerDouble(let suit):
            plan = Self.respond(hand, over: suit)
            options = ResponseBid.choices(over: .one(suit)).map(TakeoutCall.bid)
        case .rebid(let suit, let reply):
            let ladder = ResponseBid.choices(over: .one(suit))
            guard reply != .pass, let index = ladder.firstIndex(of: reply) else { return nil }
            options = ladder.dropFirst(index + 1).map(TakeoutCall.bid)
            plan = Self.rebid(hand, over: suit, reply: reply, risk: vulnerability)
        }
        guard let plan, options.contains(plan.call) else { return nil }
        self.auction = auction
        self.vulnerability = vulnerability
        recommended = plan.call
        alternative = plan.alternative
        explanation = plan.reason
        choices = options
    }

    private static func strongSuit(_ hand: Hand, value: HandEvaluation, over suit: Suit) -> SuitEvaluation? {
        guard (17...21).contains(value.highCardPoints), value.shape[1] < 5,
              !(value.isBalanced && CompetitiveAdvice.hasStop(hand, in: suit)),
              let long = value.suits.first(where: { $0.suit != suit && $0.length >= 5 }) else { return nil }
        let top = hand.ranks(in: long.suit).filter { $0.rawValue >= Rank.queen.rawValue }.count
        return top >= (long.length == 5 ? 3 : 2) ? long : nil
    }

    private static func direct(_ hand: Hand, over suit: Suit, risk: Vulnerability) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let length = hand.ranks(in: suit).count
        let others = value.suits.filter { $0.suit != suit }
        let fit = length <= 2 && others.allSatisfy { $0.length >= 3 }
        let stopped = CompetitiveAdvice.hasStop(hand, in: suit)
        if value.isBalanced && stopped && (19...21).contains(points) {
            return Plan(call: .double, reason: "With \(points) points you are too strong for a 16–18 overcall. Double first, then plan to show your balanced hand and guard by bidding no trumps.")
        }
        // A strong one-suiter can double without normal support. Keep a
        // balanced, stopped 16–18 in the natural no-trump branch.
        if let long = strongSuit(hand, value: value, over: suit) {
            return Plan(call: .double, reason: "With \(points) points and a strong \(long.suit.singular) suit, double first and plan to bid your suit next. This strong sequence can override the usual shape requirement.")
        }
        guard points <= 18 else { return nil }
        let natural = CompetitiveAdvice(hand: hand, auction: .direct(suit), vulnerability: risk)
        // A shapely minimum with all its points working outside opener’s
        // suit is a judgement decision. Keep Pass as the conservative choice.
        if points == 11, length == 1, value.shape == [4, 4, 4, 1],
           value.suits[suit.rawValue].highCardPoints == 0, risk == .eastWest {
            return Plan(call: .pass, reason: "With 11 HCP you are just below our usual 12. Only the opponents are vulnerable and you have four cards in every unbid suit. A light double also earns credit.", alternative: .double)
        }
        if let natural, natural.recommended != .pass {
            return Plan(call: .bid(natural.recommended), reason: natural.explanation,
                        alternative: fit && points >= 12 ? .double : natural.alternative.map(TakeoutCall.bid))
        }
        if fit && points >= 12 && value.shape[0] <= 5 {
            let marginal = points <= 13 && hand.ranks(in: suit).contains(.queen)
                && hand.ranks(in: suit).contains(.jack)
                && others.contains { $0.suit.major && $0.length == 3 }
            let caution = marginal ? " Pass is also reasonable. The doubleton queen and jack may be wasted and an unbid major has only three cards." : ""
            return Plan(call: .double, reason: "You have \(points) points, only \(length) in \(suit.singular)s and at least three cards in each unbid suit. Double asks partner to choose a suit. You can support any unbid suit." + caution,
                        alternative: marginal ? .pass : nil)
        }
        if (12...14).contains(points), length >= 4, value.shape[0] == 4 {
            return Plan(call: .pass, reason: "Your \(points) points are opening strength, but you have four \(suit.singular)s. Partner expects shortage there. You have no five-card overcall and need 16–18 for 1NT.")
        }
        // Avoid close light doubles and hands with a poor long suit needing judgement.
        guard let natural, !(fit && points >= 10), value.shape[0] <= 5 else { return nil }
        return Plan(call: .pass, reason: "With \(points) points you are below our 12-point double threshold. " + natural.explanation,
                    alternative: natural.alternative.map(TakeoutCall.bid))
    }

    private static func respond(_ hand: Hand, over suit: Suit) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let length = hand.ranks(in: suit).count
        if length >= 5 { return conversion(hand, over: suit) }
        guard points <= 15, value.shape[0] <= 6 else { return nil }
        let options = value.suits.filter { $0.suit != suit && $0.length >= 4 }
        let majors = options.filter { $0.suit.major }
        func response(_ holding: SuitEvaluation) -> TakeoutCall {
            let cheapest = holding.suit.rawValue < suit.rawValue ? 1 : 2
            return .bid(.suit(cheapest + (points >= 9 ? 1 : 0), holding.suit))
        }
        let guards = hand.ranks(in: suit)
        let balanced = value.isBalanced && length >= 3 && value.shape[0] <= 4
        let level = points <= 9 ? 1 : (points <= 12 ? 2 : 3)
        let noTrump = TakeoutCall.bid(.noTrump(level))
        if majors.isEmpty && balanced && points >= 6 && CompetitiveAdvice.hasStop(hand, in: suit) {
            // Leave fragile jack-only guards out of single-answer practice.
            guard guards.contains(where: { $0.rawValue >= Rank.queen.rawValue })
                || guards.contains(.ten) else { return nil }
            let minor = options.first { $0.highCardPoints >= 3 }
            let other = points <= 12 ? minor.map { response($0) } : nil
            let choice = other == nil ? "" : " Showing your four-card minor at the appropriate level also works."
            return Plan(call: noTrump, reason: "Partner is usually short in \(suit.singular)s. You have a guard there, balanced shape and no unbid four-card major. Your \(points) points put you in the \(["6–9", "10–12", "13–15"][level - 1]) range." + choice, alternative: other)
        }
        if points >= 13 {
            if let major = majors.first(where: { $0.length >= 5 }), majors.count == 1 {
                return Plan(call: .bid(.suit(4, major.suit)),
                            reason: "With \(points) HCP and \(major.length) \(major.suit.singular)s, expect at least eight trumps opposite a normal double. Bid game. A single jump would show only 9–12.")
            }
            return Plan(call: .bid(.suit(2, suit)),
                        reason: "With \(points) HCP, move towards game. There is no clear five-card major or straightforward no-trump bid. Cue bid their suit to find a fit before choosing the contract.")
        }
        if points >= 11 && (options.isEmpty || (majors.count == 2 && majors.allSatisfy { $0.length == 4 })) {
            return Plan(call: .bid(.suit(2, suit)), reason: "With \(points) points and no clear suit to choose, bid opener’s suit. This cue bid asks partner to help find a fit and keeps the auction open until you agree a suit.")
        }
        guard points <= 12, let longest = options.map(\.length).max() else { return nil }
        let tied = options.filter { $0.length == longest }
        let preferred = tied.contains(where: { $0.suit.major }) ? tied.filter { $0.suit.major } : tied
        guard let best = preferred.first else { return nil }
        let why = points >= 9 ? "Jump one level above the cheapest bid to show 9–12 points."
                              : "Bid at the cheapest level with 0–8 points, even with no honours."
        let detail = "You have \(points) points. " + why
        if longest == 5, !best.suit.major, let major = majors.first, major.length == 4 {
            // Avoid grading a three-way decision between both majors and a minor.
            guard majors.count == 1 else { return nil }
            let cheaper = major.suit.rawValue < suit.rawValue && best.suit.rawValue > suit.rawValue
            let preferMajor = major.highCardPoints > best.highCardPoints ||
                (cheaper && major.highCardPoints == best.highCardPoints)
            let reason = preferMajor
                ? "Your four \(major.suit.singular)s offer a major fit and are at least as strong in honours as your five \(best.suit.singular)s. Showing the longer suit is also sound."
                : "Your five \(best.suit.singular)s give you extra length. Showing four \(major.suit.singular)s is also reasonable because partner usually supports an unbid major."
            return Plan(call: response(preferMajor ? major : best), reason: reason + " " + detail,
                        alternative: response(preferMajor ? best : major))
        }
        var other = preferred.dropFirst().first.map(response)
        var note = tied.count > 1 ? " With equal lengths, prefer a major if available." : ""
        if other != nil {
            note += " Either of your equally long preferred suits earns credit."
        } else if best.suit.major && balanced && points >= 6 && best.highCardPoints <= 1 &&
                    guards.contains(.ace) && guards.contains(.king) {
            other = noTrump
            note = " Your major is weak and the ace and king in their suit give two stops. \(noTrump.spoken) is also sound."
        } else if best.suit.major && longest == 6 && points >= 10 && (value.losingTrickCount <= 6 ||
                    (value.shape.last == 1 && hand.cards.filter({ $0.suit != best.suit && $0.rank == .ace }).count >= 2)) &&
                    hand.ranks(in: best.suit).contains(where: { $0.highCardPoints >= 3 }) {
            other = .bid(.suit(4, best.suit))
            note = " Six trumps with a top honour and extra playing strength make a direct game bid reasonable too."
        }
        return Plan(call: response(best), reason: "Partner asks you to choose an unbid suit. You have \(longest) \(best.suit.singular)s. " + detail + note,
                    alternative: other)
    }

    /// Use only the doubler’s hand and partner’s visible call. Filter out
    /// ambiguous continuations instead of scoring them as compulsory passes.
    private static func rebid(_ hand: Hand, over suit: Suit, reply: ResponseBid, risk: Vulnerability) -> Plan? {
        guard let start = direct(hand, over: suit, risk: risk),
              start.call == .double || start.alternative == .double else { return nil }
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let strongNT = points >= 19 && value.isBalanced && CompetitiveAdvice.hasStop(hand, in: suit)
        let others = value.suits.filter { $0.suit != suit }
        let normal = hand.ranks(in: suit).count <= 2 && others.allSatisfy { $0.length >= 3 }
        let intro = "You doubled with \(points) HCP. "

        switch reply {
        case .pass: return nil
        case .noTrump(let level):
            guard value.shape[0] <= 4, normal || strongNT else { return nil }
            let range: ClosedRange<Int>
            switch level {
            case 1: range = 6...9
            case 2: range = 10...12
            default: return nil
            }
            let low = points + range.lowerBound
            let high = points + range.upperBound
            let reason = intro + "Partner has \(range.lowerBound)–\(range.upperBound) and a stopper. Together you have \(low)–\(high). "
            if low >= 25 { return Plan(call: .bid(.noTrump(3)), reason: reason + "Bid game even opposite the minimum.") }
            if high < 25 { return Plan(call: .pass, reason: reason + "Even the maximum falls short of 25.") }
            guard level == 1 else { return nil }
            return Plan(call: .bid(.noTrump(2)), reason: reason + "Invite partner to bid game with extra strength.")
        case .suit(let level, let strain):
            if strain == suit {
                guard level == 2, normal, points <= 16, value.shape[0] == 4 else { return nil }
                let majors = others.filter { $0.suit.major && $0.length == 4 }
                guard majors.count == 1, let major = majors.first else { return nil }
                let next = major.suit.rawValue < suit.rawValue ? 2 : 3
                return Plan(call: .bid(.suit(next, major.suit)),
                            reason: intro + "Partner’s cue bid shows 11+ and forces us to find a fit. Show your four \(major.suit.singular)s at the cheapest level.")
            }
            let cheapest = strain.rawValue < suit.rawValue ? 1 : 2
            let support = hand.ranks(in: strain).count
            if level == cheapest + 1 {
                guard strain.major, support >= 4, normal, points <= 18 else { return nil }
                let reason = intro + "Partner jumped, showing 9–12 and at least four \(strain.singular)s. "
                if points >= 16 {
                    return Plan(call: .bid(.suit(4, strain)), reason: reason + "You have a fit and at least 25 points together.")
                }
                guard points == 12, value.shape[0] == 4, value.isBalanced else { return nil }
                return Plan(call: .pass, reason: reason + "With a flat minimum you have at most 24 together. Decline the invitation.")
            }
            guard level == cheapest else { return nil }
            let weak = intro + "Partner’s cheapest suit reply shows 0–8 and could be made on nothing. "
            if strongNT {
                guard !(strain.major && support >= 4) else { return nil }
                return Plan(call: .bid(.noTrump(level)),
                            reason: weak + "A direct 1NT would have shown 16–18. Now show 19–21 balanced and a stopper in their suit with the cheapest no trump.")
            }
            if let long = strongSuit(hand, value: value, over: suit) {
                guard long.suit != strain, support <= 2 else { return nil }
                let next = level + (long.suit.rawValue < strain.rawValue ? 0 : 1)
                return Plan(call: .bid(.suit(next, long.suit)),
                            reason: weak + "You doubled first because you were too strong for a simple overcall. Show your strong \(long.length)-card suit now.")
            }
            guard normal else { return nil }
            if points <= 15 {
                return Plan(call: .pass, reason: weak + "You have already shown your opening strength and support. Leave partner in \(reply.spoken).")
            }
            guard support == 4, strain.major, points <= 18, value.shape[0] == 4 else { return nil }
            return Plan(call: .bid(.suit(level + 1, strain)),
                        reason: weak + "With 16–18 and four-card support, raise one level to invite game. Partner can pass.")
        }
    }

    public func feedback(for call: TakeoutCall) -> String {
        if call == recommended { return explanation }
        if call == alternative {
            if call == .double && recommended != .pass {
                return "Double also works because you have opening strength, shortage and support for all three other suits. " + explanation
            }
            return "Your alternative earns full credit. " + explanation
        }
        if case .afterPartnerDouble = auction, call == .pass {
            return "East passed. If you pass and West passes too, West plays doubled. Only consider that with exceptional trumps. " + explanation
        }
        if case .rebid = auction, call == .pass {
            return "Pass would end the auction here. " + explanation
        }
        if case .interference = auction { return explanation }
        if case .balancing = auction { return explanation }
        if call == .double {
            return "A normal double needs opening strength, shortage in their suit and support for the other suits. " + explanation
        }
        return explanation
    }
}

public struct TakeoutPractice: Sendable {
    public enum Mode: String, CaseIterable, Identifiable, Sendable {
        case mixed = "Mixed practice"
        case direct = "Decide whether to double"
        case response = "Respond to a double"
        case rebid = "Doubler’s rebid"
        case balancing = "Balancing doubles"
        case penalty = "Penalty conversions"
        case interference = "After interference"

        public var id: String { rawValue }
    }

    public let hand: Hand
    public let advice: TakeoutAdvice
    public private(set) var answer: TakeoutCall?

    public init?(deal: Deal, vulnerability: Vulnerability, rebid: Bool = false) {
        if rebid && deal[.south].cards.reduce(0, { $0 + $1.rank.highCardPoints }) < 12 { return nil }
        guard let opener = OpeningAdvice(deal[deal.dealer]), case .one(let suit) = opener.recommended else { return nil }
        let auction: TakeoutAuction
        switch deal.dealer {
        case .east where rebid:
            guard let reply = TakeoutAdvice(hand: deal[.north], auction: .afterPartnerDouble(suit),
                                            vulnerability: vulnerability),
                  case .bid(let call) = reply.recommended else { return nil }
            auction = .rebid(opening: suit, reply: call)
        case .east: auction = .direct(suit)
        case .west where !rebid:
            guard TakeoutAdvice(hand: deal[.north], auction: .direct(suit), vulnerability: vulnerability)?.recommended == .double else { return nil }
            auction = .afterPartnerDouble(suit)
        default: return nil
        }
        guard let result = TakeoutAdvice(hand: deal[.south], auction: auction, vulnerability: vulnerability) else { return nil }
        hand = deal[.south]
        advice = result
    }

    init?(hand: Hand, auction: TakeoutAuction, vulnerability: Vulnerability) {
        guard let result = TakeoutAdvice(hand: hand, auction: auction, vulnerability: vulnerability) else { return nil }
        self.hand = hand
        advice = result
    }

    public static func deal() -> TakeoutPractice { deal(mode: .mixed) }

    public static func deal(mode: Mode) -> TakeoutPractice {
        let roles = Mode.allCases.filter { $0 != .mixed }
        let selected = mode == .mixed ? (roles.randomElement() ?? .direct) : mode
        if let round = TakeoutScenario.deal(for: selected) { return round }
        let dealer: Seat = selected == .response ? .west : .east
        while true {
            guard let round = TakeoutPractice(deal: Deal.random(dealer: dealer),
                                             vulnerability: Vulnerability.allCases.randomElement() ?? .neither,
                                             rebid: selected == .rebid) else { continue }
            // Keep decisions other than routine passes visible in the mix.
            if selected == .direct, round.advice.recommended != .double,
               round.advice.alternative != .double, Int.random(in: 0..<8) != 0 { continue }
            if selected == .rebid && round.advice.recommended == .pass && Bool.random() { continue }
            return round
        }
    }

    public mutating func choose(_ call: TakeoutCall) {
        guard answer == nil, advice.choices.contains(call) else { return }
        answer = call
    }

    public mutating func retry() { answer = nil }
}
