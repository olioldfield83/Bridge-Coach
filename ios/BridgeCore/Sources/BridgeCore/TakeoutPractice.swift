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
    case afterPartnerDouble(Suit)
}

public struct TakeoutAdvice: Sendable {
    public let auction: TakeoutAuction
    public let vulnerability: Vulnerability
    public let recommended: TakeoutCall
    public let alternative: TakeoutCall?
    public let explanation: String
    public let choices: [TakeoutCall]

    private struct Plan {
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
        case .afterPartnerDouble(let suit):
            plan = Self.respond(hand, over: suit)
            options = ResponseBid.choices(over: .one(suit)).map(TakeoutCall.bid)
        }
        guard let plan, options.contains(plan.call) else { return nil }
        self.auction = auction
        self.vulnerability = vulnerability
        recommended = plan.call
        alternative = plan.alternative
        explanation = plan.reason
        choices = options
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
        guard points <= 18 else { return nil }
        if points >= 17, let long = others.first(where: { $0.length >= 6 }),
           hand.ranks(in: long.suit).filter({ $0.rawValue >= Rank.queen.rawValue }).count >= 2 {
            return Plan(call: .double, reason: "With \(points) points and a strong \(long.suit.singular) suit, double first and plan to bid your suit next. This strong sequence can override the usual shape requirement.")
        }
        let natural = CompetitiveAdvice(hand: hand, auction: .direct(suit), vulnerability: risk)
        if let natural, natural.recommended != .pass {
            return Plan(call: .bid(natural.recommended), reason: natural.explanation,
                        alternative: fit && points >= 12 ? .double : nil)
        }
        if fit && points >= 12 && value.shape[0] <= 5 {
            return Plan(call: .double, reason: "You have \(points) points, only \(length) in \(suit.singular)s and at least three cards in each unbid suit. Double asks partner to choose a suit. You can support any reply.")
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
        guard points <= 15, length <= 4, value.shape[0] <= 6 else { return nil }
        let options = value.suits.filter { $0.suit != suit && $0.length >= 4 }
        let majors = options.filter { $0.suit.major }
        if majors.isEmpty && value.isBalanced && length >= 3 && points >= 6 &&
            CompetitiveAdvice.hasStop(hand, in: suit) && value.shape[0] <= 4 {
            let level = points <= 9 ? 1 : (points <= 12 ? 2 : 3)
            return Plan(call: .bid(.noTrump(level)), reason: "Partner is usually short in \(suit.singular)s. You have a guard there, balanced shape and no unbid four-card major. Your \(points) points put you in the \(["6–9", "10–12", "13–15"][level - 1]) range.")
        }
        if points >= 11 && (options.isEmpty || (majors.count == 2 && majors.allSatisfy { $0.length == 4 })) {
            return Plan(call: .bid(.suit(2, suit)), reason: "With \(points) points and no clear suit to choose, bid opener’s suit. This cue bid asks partner to help find a fit and keeps the auction open until you agree a suit.")
        }
        guard points <= 12, let longest = options.map(\.length).max() else { return nil }
        let tied = options.filter { $0.length == longest }
        let preferred = tied.contains(where: { $0.suit.major }) ? tied.filter { $0.suit.major } : tied
        guard let best = preferred.first else { return nil }
        let jump = points >= 9
        func response(_ holding: SuitEvaluation) -> TakeoutCall {
            let cheapest = holding.suit.rawValue < suit.rawValue ? 1 : 2
            return .bid(.suit(cheapest + (jump ? 1 : 0), holding.suit))
        }
        let why = jump ? "Jump one level above the cheapest bid to show 9–12 points."
                       : "Bid at the cheapest level with 0–8 points, even with no honours."
        let tie = tied.count > 1 ? " With equal lengths, prefer a major if available." : ""
        return Plan(call: response(best), reason: "Partner asks you to choose an unbid suit. You have \(longest) \(best.suit.singular)s and \(points) points.\(tie) " + why,
                    alternative: preferred.dropFirst().first.map(response))
    }

    public func feedback(for call: TakeoutCall) -> String {
        if call == recommended { return explanation }
        if call == alternative { return "That is a reasonable alternative. " + explanation }
        if case .afterPartnerDouble = auction, call == .pass {
            return "East passed. If you pass and West passes too, West plays doubled. Only consider that with exceptional trumps. " + explanation
        }
        if call == .double {
            return "A normal double needs opening strength, shortage in their suit and support for the other suits. " + explanation
        }
        return explanation
    }
}

public struct TakeoutPractice: Sendable {
    public let hand: Hand
    public let advice: TakeoutAdvice
    public private(set) var answer: TakeoutCall?

    public init?(deal: Deal, vulnerability: Vulnerability) {
        guard let opener = OpeningAdvice(deal[deal.dealer]), case .one(let suit) = opener.recommended else { return nil }
        let auction: TakeoutAuction
        switch deal.dealer {
        case .east: auction = .direct(suit)
        case .west:
            guard TakeoutAdvice(hand: deal[.north], auction: .direct(suit), vulnerability: vulnerability)?.recommended == .double else { return nil }
            auction = .afterPartnerDouble(suit)
        default: return nil
        }
        guard let result = TakeoutAdvice(hand: deal[.south], auction: auction, vulnerability: vulnerability) else { return nil }
        hand = deal[.south]
        advice = result
    }

    public static func deal() -> TakeoutPractice {
        while true {
            // Sample more West openings because North must also qualify for a double.
            let dealer: Seat = Int.random(in: 0..<5) == 0 ? .east : .west
            guard let round = TakeoutPractice(deal: Deal.random(dealer: dealer),
                                             vulnerability: Vulnerability.allCases.randomElement() ?? .neither) else { continue }
            if dealer == .east && round.advice.recommended != .double && Int.random(in: 0..<8) != 0 { continue }
            return round
        }
    }

    public mutating func choose(_ call: TakeoutCall) {
        guard answer == nil, advice.choices.contains(call) else { return }
        answer = call
    }

    public mutating func retry() { answer = nil }
}
