extension TakeoutAdvice {
    /// Protective seat only. These examples deliberately avoid close choices
    /// between a natural overcall and reopening with a double.
    static func balance(_ hand: Hand, over suit: Suit, risk: Vulnerability) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let length = hand.ranks(in: suit).count
        let intro = "Two passes bring the decision to you. Passing ends the auction. "
        guard value.shape[0] <= 4 else { return nil }
        if points <= 7 {
            return Plan(call: .pass, reason: intro + "Even allowing for partner’s possible values, your \(points) HCP are too few for our balancing double.")
        }
        if value.isBalanced, length >= 3, CompetitiveAdvice.hasStop(hand, in: suit) {
            if (11...14).contains(points) {
                return Plan(call: .bid(.noTrump(1)), reason: intro + "You have \(points) balanced with a stopper. A protective 1NT shows 11–14 here. The direct overcall would need 16–18.")
            }
            if (15...18).contains(points) {
                return Plan(call: .double, reason: intro + "With \(points) balanced and a stopper you exceed the protective 1NT range. Double first and plan a minimum no-trump rebid to show 15–18.")
            }
        }
        let others = value.suits.filter { $0.suit != suit }
        guard (9...14).contains(points), length <= 2, others.allSatisfy({ $0.length >= 3 }),
              others.filter({ $0.suit.major }).allSatisfy({ $0.length == 4 }) else { return nil }
        let close = points == 9 && risk.includes(.south)
        let caution = close ? " Vulnerable at the bottom of the range, Pass also earns credit." : ""
        return Plan(call: .double, reason: intro + "With \(points) HCP, shortage and support for the other suits, protect partner by doubling. Allow roughly three points less than in direct seat because partner may have values without a suitable call." + caution,
                    alternative: close ? .pass : nil)
    }

    /// The auction is still doubled. Length by itself does not guarantee tricks.
    static func conversion(_ hand: Hand, over suit: Suit) -> Plan? {
        let trumps = hand.ranks(in: suit)
        guard trumps.count >= 5 else { return nil }
        let sideAce = hand.cards.contains { $0.suit != suit && $0.rank == .ace }
        if [Rank.ace, .king, .queen, .jack].allSatisfy({ trumps.contains($0) }), sideAce {
            return Plan(call: .pass, reason: "Pass converts partner’s takeout double to penalties if West passes too. You have at least five trumps headed by A–K–Q–J plus an outside ace. Defending offers real trump tricks. Partner should consider a trump lead.")
        }
        let value = HandEvaluation(hand)
        let escapes = value.suits.filter { $0.suit != suit && $0.length >= 4 }
        guard trumps.count == 5, trumps.allSatisfy({ $0.rawValue < Rank.jack.rawValue }),
              value.highCardPoints <= 8, escapes.count == 1, let escape = escapes.first else { return nil }
        let level = escape.suit.rawValue < suit.rawValue ? 1 : 2
        return Plan(call: .bid(.suit(level, escape.suit)),
                    reason: "Five low trumps are not five tricks. Partner asked you to choose a suit. With \(value.highCardPoints) HCP show your \(escape.length) \(escape.suit.singular)s at the cheapest level.")
    }

    static func freeResponse(_ hand: Hand, over suit: Suit, east: AuctionCall) -> Plan? {
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let unbid = value.suits.filter { $0.suit != suit }
        switch east {
        case .redouble:
            guard points <= 5, let exit = unbid.first(where: { $0.length >= 5 }),
                  value.shape[1] <= 4 else { return nil }
            let level = exit.suit.rawValue < suit.rawValue ? 1 : 2
            return Plan(call: .bid(.suit(level, exit.suit)), reason: "East redoubled, so the original contract is still live. With a weak hand and a clear \(exit.length)-card suit, show partner a cheap escape in \(exit.suit.singular)s.")
        case .bid(let level, let strain):
            let raise = strain == suit && level == 2
            let newBid = level == 1 && (strain.map { $0.rawValue < suit.rawValue } ?? true)
            guard raise || newBid else { return nil }
            let available = unbid.filter { $0.suit != strain }
            let intro = "East’s bid cancels the double. You are free to pass. "
            if points <= 4, value.shape[0] <= 4 {
                return Plan(call: .pass, reason: intro + "With only \(points) HCP and no long suit, leave the next decision to partner.")
            }
            if raise, (8...10).contains(points) {
                let pair = available.filter { $0.suit.major != suit.major }
                if pair.count == 2, pair.allSatisfy({ $0.length == 4 }), value.shape[0] == 4,
                   !suit.major || available.allSatisfy({ !$0.suit.major || $0.length < 4 }) {
                    let suits = suit.major ? "both minors and no four-card unbid major" : "both majors"
                    return Plan(call: .double, reason: intro + "After their raise, our responsive double shows \(suits). With \(points) HCP, ask partner to choose. This double is for takeout.")
                }
            }
            guard (6...9).contains(points), value.shape[1] < 5,
                  let long = available.first(where: { $0.length == 5 && $0.highCardPoints >= 4 }) else { return nil }
            let next = level + (long.suit.rawValue < (strain?.rawValue ?? -1) ? 0 : 1)
            guard next <= 2 else { return nil }
            return Plan(call: .bid(.suit(next, long.suit)), reason: intro + "With \(points) HCP and a good five-card suit, compete voluntarily in \(long.suit.singular)s. Count the cheapest level from East’s bid.")
        default: return nil
        }
    }
}

/// Assume the auction, as in advanced practice. Randomise only the small
/// cards so rare penalty decisions appear without searching thousands of deals.
struct TakeoutScenario: Sendable {
    let auction: TakeoutAuction
    let holding: String

    init(_ auction: TakeoutAuction, _ holding: String) {
        self.auction = auction
        self.holding = holding
    }

    static let balancing: [Self] = [
        Self(.balancing(.hearts), "KJxx x Qxxx Kxxx"),
        Self(.balancing(.spades), "xx AQxx Kxxx Jxx"),
        Self(.balancing(.clubs), "Axxx Kxxx QJxx x"),
        Self(.balancing(.diamonds), "Kxxx Qxxx x Jxxx"),
        Self(.balancing(.spades), "Qxx Jxxx xxx Kxx"),
        Self(.balancing(.hearts), "Qxx KJx Axxx Qxx"),
        Self(.balancing(.clubs), "Kxx Qxx AJxx Kxx"),
        Self(.balancing(.diamonds), "KJx Axx AQx Qxxx")
    ]

    static let penalties: [Self] = [
        Self(.afterPartnerDouble(.hearts), "Axx AKQJx xxx xx"),
        Self(.afterPartnerDouble(.spades), "AKQJx xxx Ax xxx"),
        Self(.afterPartnerDouble(.diamonds), "xx Axx AKQJx xxx"),
        Self(.afterPartnerDouble(.clubs), "xxx xx Axx AKQJx"),
        Self(.afterPartnerDouble(.hearts), "KQxx xxxxx xx xx"),
        Self(.afterPartnerDouble(.spades), "xxxxx KJxx xx xx"),
        Self(.afterPartnerDouble(.diamonds), "xx xx xxxxx AQxx"),
        Self(.afterPartnerDouble(.clubs), "xx Axxx xx xxxxx")
    ]

    static let interference: [Self] = [
        Self(.interference(opening: .clubs, east: .bid(2, .clubs)), "KJxx Axxx xxx xx"),
        Self(.interference(opening: .diamonds, east: .bid(2, .diamonds)), "AQxx Kxxx xx xxx"),
        Self(.interference(opening: .hearts, east: .bid(2, .hearts)), "xxx xx KQxx Axxx"),
        Self(.interference(opening: .spades, east: .bid(2, .spades)), "xx xxx Axxx KJxx"),
        Self(.interference(opening: .hearts, east: .bid(2, .hearts)), "Qxxx xx Jxxx xxx"),
        Self(.interference(opening: .clubs, east: .bid(1, .hearts)), "Jxxx xxx Qxxx xx"),
        Self(.interference(opening: .diamonds, east: .bid(1, .spades)), "xxx KQxxx xx Qxx"),
        Self(.interference(opening: .clubs, east: .bid(1, .hearts)), "AJxxx xxx Qxx xx"),
        Self(.interference(opening: .hearts, east: .bid(2, .hearts)), "KQxxx xx Axx xxx"),
        Self(.interference(opening: .hearts, east: .bid(1, nil)), "xxx xxx Qxxx Jxx"),
        Self(.interference(opening: .clubs, east: .bid(1, nil)), "KQxxx xxx Qxx xx"),
        Self(.interference(opening: .spades, east: .redouble), "xx QJxxx xxx xxx"),
        Self(.interference(opening: .diamonds, east: .redouble), "Kxxxx xxx xx xxx")
    ]

    func round(risk: Vulnerability) -> TakeoutPractice? {
        let groups = holding.split(separator: " ")
        guard groups.count == 4 else { return nil }
        var cards: [Card] = []
        for (suit, group) in zip(Suit.allCases, groups) {
            var spots = Rank.allCases.filter { $0.rawValue <= 9 }.shuffled()
            for character in group {
                guard let rank = character == "x" ? spots.popLast() : Rank.allCases.first(where: { $0.symbol == String(character) })
                else { return nil }
                cards.append(Card(suit, rank))
            }
        }
        guard let hand = Hand(cards: cards) else { return nil }
        return TakeoutPractice(hand: hand, auction: auction, vulnerability: risk)
    }

    static func deal(for mode: TakeoutPractice.Mode) -> TakeoutPractice? {
        let pool: [Self]
        switch mode {
        case .balancing: pool = balancing
        case .penalty: pool = penalties
        case .interference: pool = interference
        default: return nil
        }
        let risk = Vulnerability.allCases.randomElement() ?? .neither
        for example in pool.shuffled() {
            if let round = example.round(risk: risk) { return round }
        }
        return nil
    }
}
