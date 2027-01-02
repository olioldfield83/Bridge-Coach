/// South declares. Only the selected defender is controlled by the learner.
public struct DefenceTable: Sendable {
    public enum Position: String, CaseIterable, Sendable {
        case west = "West", east = "East"
        public var seat: Seat { self == .west ? .west : .east }
    }

    public struct Advice: Equatable, Sendable {
        public let card: Card
        public let reason: String
    }

    private let board: Deal
    private var play: BoardPlay
    public let position: Position
    public let game: PracticeGame
    public let vulnerability: Vulnerability
    public private(set) var paused = false
    public private(set) var notes: [Advice] = []

    public init(deal: Deal, position: Position, game: PracticeGame, vulnerability: Vulnerability) {
        board = deal
        self.position = position
        self.game = game
        self.vulnerability = vulnerability
        play = BoardPlay(deal: deal, declarer: .south, trump: game.trump)
        advance()
    }

    public static func deal(_ game: PracticeGame, as position: Position) -> Self {
        var board = Deal.random(dealer: .south)
        while !game.fits(board) { board = Deal.random(dealer: .south) }
        return Self(deal: board, position: position, game: game,
                    vulnerability: Vulnerability.allCases.randomElement() ?? .neither)
    }

    public var hand: [Card] { play.remaining(for: position.seat) }
    public var dummy: [Card]? {
        history.isEmpty && play.currentTrick.isEmpty ? nil : play.remaining(for: .north)
    }
    public var history: [CompletedTrick] { play.history }
    public var current: [Play] {
        paused || play.isComplete ? history.last?.plays ?? [] : play.currentTrick
    }
    public var legal: [Card] { !paused && play.turn == position.seat ? play.legalCards : [] }
    public var taken: Int { play.defenderTricks }
    public var target: Int { 14 - (game.level + 6) }
    public var score: DuplicateScore? {
        try? play.score(level: game.level, vulnerability: vulnerability)
    }

    /// Save the suggestion before any later cards can influence the explanation.
    public var hint: Advice? {
        guard !legal.isEmpty, let card = defensiveCard(position.seat) else { return nil }
        func explain(_ text: String) -> Advice { Advice(card: card, reason: text) }
        if legal.count == 1 { return explain("There is only one legal card to play.") }
        guard let lead = current.first else {
            if history.isEmpty {
                if let advice = LeadAdvice(hand: board[position.seat], suit: card.suit, game: game), advice.card == card {
                    return explain(advice.reason)
                }
                if game.trump != nil && hand.filter({ $0.suit == card.suit }).count == 1 {
                    return explain("A singleton can set up a ruff if partner gains the lead and returns the suit while you still have a trump.")
                }
                return explain("Consider this opening lead from your own holding. Dummy appears only after you lead.")
            }
            if game.trump == nil && history.first?.plays.first?.card.suit == card.suit {
                return explain("Returning the opening suit can establish long cards before South makes nine tricks.")
            }
            if game.trump != nil && history.contains(where: { trick in
                trick.plays.first?.card.suit == card.suit &&
                trick.plays.contains { $0.seat == position.seat.next.next && $0.card.suit != card.suit }
            }) {
                return explain("Partner has shown out of this suit. A return may give partner a ruff if any trumps remain.")
            }
            return explain("Check dummy for winners and entries. Consider cashing established tricks or developing length before declarer can discard losers.")
        }
        let best = current.dropFirst().reduce(lead) { $0.winning(against: $1, trump: game.trump) }
        let partnerWinning = best.seat == position.seat.next.next
        let beats = best.winning(against: Play(seat: position.seat, card: card), trump: game.trump).seat == position.seat
        if card.suit != lead.card.suit {
            if beats { return explain("You are void. This trump can take the lead over the cards played so far. Check for a possible overruff.") }
            return explain(partnerWinning ? "Partner is ahead. Consider discarding rather than spending a trump." : "You cannot follow suit. Try to keep winners, guarded honours and useful trumps.")
        }
        if current.count == 3 {
            if partnerWinning { return explain("Partner is winning and you play last. Keep your high cards for later.") }
            return explain(beats ? "Win as cheaply as possible. Nobody plays after you." : "You cannot beat the winning card. Follow low and keep strength for later.")
        }
        if current.count == 1 {
            if beats && lead.card.rank.rawValue >= Rank.jack.rawValue {
                return explain("Covering an honour can force out a higher card and promote a lower honour for your side.")
            }
            return explain("Second hand often plays low. Before spending an honour, consider whether declarer can simply cover it.")
        }
        if partnerWinning && !beats { return explain("Partner is ahead. Check whether playing higher would improve your side’s chances.") }
        return explain(beats ? "Third hand often plays high to make South spend strength. Use the lowest of equivalent honours and check dummy if it plays last." : "Check what dummy can beat and save strength when a higher card is unlikely to help.")
    }

    /// Only describe a missed winner when the learner closed the trick.
    /// A comparison in an earlier seat would need a speculative continuation.
    public func fourthSeatReview(at index: Int) -> String? {
        guard history.indices.contains(index), notes.indices.contains(index) else { return nil }
        let trick = history[index]
        guard let last = trick.plays.last, last.seat == position.seat,
              last.card != notes[index].card else { return nil }
        let partner = position.seat.next.next
        let previous = trick.plays[1...2].reduce(trick.plays[0]) { $0.winning(against: $1, trump: game.trump) }
        if previous.seat == partner && trick.winner == position.seat {
            return "Partner was already winning. Overtaking changes the lead, so check whether you needed the lead in your hand."
        }
        let alternative = Play(seat: position.seat, card: notes[index].card)
        guard previous.winning(against: alternative, trump: game.trump).seat == position.seat else { return nil }
        if trick.winner != position.seat { return "You could have won this trick. If you ducked deliberately, check what you gained by leaving declarer on lead." }
        if last.card.suit == alternative.card.suit && last.card.rank.rawValue > alternative.card.rank.rawValue {
            return "A lower card would also have won. Consider keeping the higher card for a later trick."
        }
        return nil
    }

    public mutating func choose(_ card: Card) {
        guard legal.contains(card), let suggestion = hint else { return }
        notes.append(suggestion)
        put(card, from: position.seat)
        advance()
    }

    public mutating func nextTrick() {
        guard paused else { return }
        paused = false
        advance()
    }

    public mutating func restart() {
        self = Self(deal: board, position: position, game: game, vulnerability: vulnerability)
    }

    private func defensiveCard(_ seat: Seat) -> Card? {
        guard let dummy else { return Defence.opening(hand: board[seat], game: game) }
        return Defence(seat: seat, legal: play.legalCards, dummy: dummy, trump: game.trump,
                       trick: play.currentTrick, past: history.map(\.plays)).choose()
    }

    private mutating func put(_ card: Card, from seat: Seat) {
        do {
            try play.play(card, from: seat)
            paused = play.currentTrick.isEmpty && !play.isComplete
        } catch { assertionFailure("Unexpected illegal play in defence practice") }
    }

    private mutating func advance() {
        while !paused, let seat = play.turn, seat != position.seat {
            let card: Card?
            if seat == .east || seat == .west {
                card = defensiveCard(seat)
            } else {
                card = DeclarerPolicy.choose(seat: seat, legal: play.legalCards,
                    opposite: play.remaining(for: seat.next.next), trump: game.trump,
                    trick: play.currentTrick, played: history.flatMap(\.plays).map(\.card))
            }
            guard let card else { return }
            put(card, from: seat)
            if play.turn == seat && !paused { return }
        }
    }
}

/// A practice opponent with access to the declaring side and public play only.
enum DeclarerPolicy {
    static func choose(seat: Seat, legal: [Card], opposite: [Card], trump: Suit?,
                       trick: [Play], played: [Card]) -> Card? {
        let sorted = legal.sorted { a, b in
            if (a.suit == trump) != (b.suit == trump) { return b.suit == trump }
            if a.rank == b.rank { return a.suit.rawValue < b.suit.rawValue }
            return a.rank.rawValue < b.rank.rawValue
        }
        guard let lead = trick.first else {
            let known = Set(played + legal + opposite)
            let trumps = sorted.filter { $0.suit == trump }
            if !trumps.isEmpty && known.filter({ $0.suit == trump }).count < 13 {
                if let top = trumps.last, opposite.contains(where: { $0.suit == trump && $0.rank.rawValue > top.rank.rawValue }) {
                    return trumps.first
                }
                return trumps.last
            }
            let suit = Suit.allCases.filter { suit in legal.contains { $0.suit == suit } }.max { a, b in
                func weight(_ suit: Suit) -> Int {
                    let cards = (legal + opposite).filter { $0.suit == suit }
                    return cards.count + (cards.contains(Card(suit, .ace)) ? 14 : 0)
                }
                return weight(a) < weight(b)
            }
            let holding = sorted.filter { $0.suit == suit }
            if let top = holding.last, opposite.contains(where: { $0.suit == suit && $0.rank.rawValue > top.rank.rawValue }) {
                return holding.first
            }
            return holding.last
        }
        let best = trick.dropFirst().reduce(lead) { $0.winning(against: $1, trump: trump) }
        if best.seat == seat.next.next {
            if trick.count == 3 || sorted.first?.suit != lead.card.suit { return sorted.first }
            let known = Set(played + legal + opposite + trick.map(\.card))
            let threatened = Rank.allCases.contains { rank in
                rank.rawValue > best.card.rank.rawValue && !known.contains(Card(best.card.suit, rank))
            }
            if !threatened { return sorted.first }
        }
        if trick.count == 1 && sorted.first?.suit == lead.card.suit &&
            opposite.contains(where: { $0.suit == lead.card.suit && $0.rank == .ace }) {
            return sorted.first
        }
        let winners = sorted.filter {
            best.winning(against: Play(seat: seat, card: $0), trump: trump).seat == seat
        }
        if trick.count == 2 && sorted.first?.suit == lead.card.suit { return winners.last ?? sorted.first }
        return winners.first ?? sorted.first
    }
}
