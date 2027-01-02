/// The opening leader plays before dummy is exposed. Subsequent decisions
/// receive only legal cards, exposed dummy cards and public tricks.
struct Defence {
    let seat: Seat
    let legal: [Card]
    let dummy: [Card]
    let trump: Suit?
    let trick: [Play]
    let past: [[Play]]

    var declarer: Seat = .south
    private var dummySeat: Seat { declarer.next.next }

    private var partner: Seat { seat.next.next }
    private var played: [Card] { past.flatMap { $0.map(\.card) } }

    static func opening(hand: Hand, game: PracticeGame) -> Card? {
        opening(hand: hand, trump: game.trump)
    }

    static func opening(hand: Hand, trump: Suit?) -> Card? {
        var best: (card: Card, score: Int)?
        for suit in Suit.allCases where suit != trump {
            let holding = hand.cards.filter { $0.suit == suit }
            guard let top = holding.first, let low = holding.last else { continue }
            let advice = LeadAdvice(hand: hand, suit: suit, trump: trump)
            let score: Int
            let card: Card
            if trump == nil {
                // Develop length. Prefer a recognised sequence on a tie.
                let sequence = advice.map { holding.prefix(2).contains($0.card) } ?? false
                score = holding.count * 10 + (sequence ? 5 : 0) + (advice == nil ? 0 : 1)
                card = advice?.card ?? (holding.count >= 4 ? holding[3] : low)
            } else {
                let hasAK = top.rank == .ace && holding.contains(Card(suit, .king))
                let canRuff = hand.ranks(in: trump ?? suit).count >= 2
                if hasAK { score = 100 }
                else if holding.count == 1 && canRuff && top.rank.rawValue < Rank.jack.rawValue { score = 90 }
                else if advice != nil && holding.count >= 3 { score = 80 + holding.count }
                else if top.rank == .ace { score = 1 }
                else if advice != nil && canRuff { score = 60 }
                else { score = 20 + holding.count }
                // Avoid leading away from an unsupported ace against a suit contract.
                card = advice?.card ?? (top.rank == .ace ? top : low)
            }
            if score > (best?.score ?? -1) { best = (card, score) }
        }
        return best?.card ?? hand.cards.last
    }

    /// Ascending rank with an explicit suit tie-break for reproducible replays.
    private func cheaper(_ a: Card, _ b: Card) -> Bool {
        if a.rank == b.rank { return a.suit.rawValue < b.suit.rawValue }
        return a.rank.rawValue < b.rank.rawValue
    }

    private func shownVoid(_ player: Seat, in suit: Suit) -> Bool {
        past.contains { round in
            round.first?.card.suit == suit && round.contains { $0.seat == player && $0.card.suit != suit }
        }
    }

    private func master(_ card: Card) -> Bool {
        let out = played
        return !Rank.allCases.contains { rank in
            rank.rawValue > card.rank.rawValue && !out.contains(Card(card.suit, rank))
        }
    }

    private func discard() -> Card? {
        let plain = legal.filter { $0.suit != trump }
        // Preserve masters, trumps and the last small cards guarding honours.
        func cost(_ card: Card) -> Int {
            let suit = plain.filter { $0.suit == card.suit }
            let guardNeeded = suit.contains { honour in
                let rank = honour.rank.rawValue
                return rank >= Rank.jack.rawValue && rank < Rank.ace.rawValue && suit.count <= 15 - rank
            }
            return (master(card) ? 100 : 0) + (guardNeeded ? 20 : 0) + card.rank.rawValue
        }
        return plain.min { a, b in
            let left = cost(a), right = cost(b)
            return left == right ? cheaper(a, b) : left < right
        } ?? legal.min(by: cheaper)
    }

    private func leadAgain() -> Card? {
        let plain = legal.filter { $0.suit != trump }
        let safe = plain.filter { card in
            guard let trump else { return true }
            let dummyRuffs = !dummy.contains { $0.suit == card.suit } && dummy.contains { $0.suit == trump }
            let declarerRuffs = shownVoid(declarer, in: card.suit) && !shownVoid(declarer, in: trump)
            return !dummyRuffs && !declarerRuffs
        }
        if safe.isEmpty, let trump, let low = legal.filter({ $0.suit == trump }).min(by: cheaper) {
            return low
        }
        let pool = safe.isEmpty ? plain : safe
        if let trump, !shownVoid(partner, in: trump) {
            let known = played + dummy + legal
            if known.filter({ $0.suit == trump }).count < 13,
               let ruff = safe.filter({ shownVoid(partner, in: $0.suit) }).min(by: cheaper) {
                return ruff
            }
        }
        if let winner = pool.filter(master).min(by: cheaper) { return winner }
        if trump == nil, let suit = past.first?.first?.card.suit,
           !shownVoid(partner, in: suit) {
            let returns = pool.filter { $0.suit == suit }.sorted(by: cheaper)
            if returns.count == 2 { return returns.last }
            if let low = returns.first { return low }
        }
        let longest = Suit.allCases.max { a, b in
            pool.filter { $0.suit == a }.count < pool.filter { $0.suit == b }.count
        }
        return pool.filter { $0.suit == longest }.min(by: cheaper) ?? legal.min(by: cheaper)
    }

    func choose() -> Card? {
        guard legal.count > 1 else { return legal.first }
        guard let lead = trick.first else { return leadAgain() }
        let best = trick.dropFirst().reduce(lead) { $0.winning(against: $1, trump: trump) }
        let follows = legal.first?.suit == lead.card.suit
        let low = legal.min(by: cheaper)
        let winners = legal.filter {
            best.winning(against: Play(seat: seat, card: $0), trump: trump).seat == seat
        }.sorted(by: cheaper)

        if !follows {
            if best.seat == partner { return discard() }
            // Do not ruff a loser in front of a visible, higher ruff.
            if seat.next == dummySeat, !dummy.contains(where: { $0.suit == lead.card.suit }),
               let trump, let high = dummy.filter({ $0.suit == trump }).max(by: cheaper) {
                return winners.first { $0.rank.rawValue > high.rank.rawValue } ?? discard()
            }
            return winners.first ?? discard()
        }
        guard let cheapest = winners.first else { return low }
        if trick.count == 3 { return best.seat == partner ? low : cheapest }
        if trick.count == 1 {
            // Second hand low. Cover an isolated honour, but wait with
            // touching honours still visible in dummy.
            if lead.card.rank.rawValue >= Rank.jack.rawValue {
                if lead.seat == dummySeat && dummy.contains(where: {
                    $0.suit == lead.card.suit && $0.rank.rawValue == lead.card.rank.rawValue - 1
                }) { return low }
                return cheapest
            }
            return low
        }

        // Third hand. When dummy plays last we can see what needs beating.
        if seat.next == dummySeat {
            let threat = dummy.filter { $0.suit == lead.card.suit }.max(by: cheaper)
            guard let threat else {
                if let trump, dummy.contains(where: { $0.suit == trump }) { return low }
                return best.seat == partner ? low : cheapest
            }
            if best.seat == partner && best.card.rank.rawValue > threat.rank.rawValue { return low }
            return winners.first { $0.rank.rawValue > threat.rank.rawValue } ?? low
        }
        if best.seat == partner {
            let known = Set(played + legal + dummy + trick.map(\.card))
            let couldBeat = Rank.allCases.contains { rank in
                rank.rawValue > best.card.rank.rawValue && !known.contains(Card(best.card.suit, rank))
            }
            if !couldBeat { return low }
        }
        if seat.next == declarer, let trump, shownVoid(declarer, in: lead.card.suit),
           lead.card.suit != trump, !shownVoid(declarer, in: trump) { return low }
        // Force out declarer’s high card, playing the bottom of equal honours.
        guard var high = winners.last else { return low }
        let out = played
        for next in winners.dropLast().reversed() {
            let gap = (next.rank.rawValue + 1)..<high.rank.rawValue
            guard gap.allSatisfy({ raw in out.contains { $0.suit == high.suit && $0.rank.rawValue == raw } }) else { break }
            high = next
        }
        return high
    }
}
