/// South declares. North is exposed after West leads. Defenders consult only
/// their own legal cards and public play, never another player's hidden cards.
public struct DeclarerTable: Sendable {
    private let board: Deal
    private var play: BoardPlay
    public let game: PracticeGame
    public let vulnerability: Vulnerability
    public private(set) var paused = false

    public init(deal: Deal, game: PracticeGame, vulnerability: Vulnerability) {
        board = deal
        self.game = game
        self.vulnerability = vulnerability
        play = BoardPlay(deal: deal, declarer: .south, trump: game.trump)
        defend()
    }

    public static func deal(_ game: PracticeGame) -> DeclarerTable {
        while true {
            let board = Deal.random(dealer: .south)
            if game.fits(board) {
                return DeclarerTable(deal: board, game: game, vulnerability: Vulnerability.allCases.randomElement() ?? .neither)
            }
        }
    }

    public var turn: Seat? { paused ? nil : play.turn }
    public var legal: [Card] { paused ? [] : play.legalCards }
    public var dummy: [Card] { play.remaining(for: .north) }
    public var south: [Card] { play.remaining(for: .south) }
    public var history: [CompletedTrick] { play.history }
    public var current: [Play] {
        if paused || play.isComplete { return history.last?.plays ?? [] }
        return play.currentTrick
    }
    public var taken: Int { play.declarerTricks }
    public var lost: Int { play.defenderTricks }
    public var target: Int { game.level + 6 }
    /// Count public plays once, including an unfinished trick. The paused
    /// display repeats the last completed trick, so don't use current here.
    public var outstandingTrumps: Int? {
        guard let trump = game.trump else { return nil }
        let visible = (dummy + south).filter { $0.suit == trump }.count
        let played = (history.flatMap(\.plays) + play.currentTrick).filter { $0.card.suit == trump }.count
        return 13 - visible - played
    }

    public var planningHint: String {
        let needed = max(0, target - taken)
        if needed == 0 { return "Contract made. Count safe overtricks before taking another risk." }
        if lost > 13 - target { return "The contract is down. Try to limit the penalty by taking the remaining winners." }
        let goal = "Tricks still needed: \(needed). "
        if let count = outstandingTrumps {
            if count == 0 { return goal + "The defenders have no trumps left. Check entries to your long suits." }
            return goal + "Defenders’ trumps still out: \(count). Before drawing them, check whether you need a ruff in the shorter trump hand."
        }
        if history.isEmpty && play.currentTrick.count == 1 {
            let count = Self.topTricks(dummy: dummy, south: south)
            return goal + "Top tricks on paper: \(count). Count consecutive honours from each ace, then check for blocked suits and entries. Which suit could you establish?"
        }
        return goal + "Count your immediate winners. Which suit can supply the missing tricks, and how will you reach it once it is established?"
    }

    /// The two hands must follow together. A-K opposite Q-J gives two
    /// immediate rounds, even though the partnership holds four honours.
    static func topTricks(dummy: [Card], south: [Card]) -> Int {
        var total = 0
        for suit in Suit.allCases {
            let northRanks = dummy.filter { $0.suit == suit }.map(\.rank)
            let southRanks = south.filter { $0.suit == suit }.map(\.rank)
            let ranks = Set(northRanks + southRanks)
            let run = Rank.allCases.reversed().prefix { ranks.contains($0) }
            total += min(run.count, max(northRanks.count, southRanks.count))
        }
        return total
    }

    public var score: DuplicateScore? {
        guard play.isComplete else { return nil }
        return try? DuplicateScore.calculate(level: game.level, trump: game.trump, declarer: .south,
                                             vulnerability: vulnerability, declarerTricks: taken)
    }

    public mutating func choose(_ card: Card) {
        guard let seat = turn, seat == .south || seat == .north, legal.contains(card) else { return }
        put(card, from: seat)
        defend()
    }

    public mutating func nextTrick() {
        guard paused else { return }
        paused = false
        defend()
    }

    public mutating func restart() {
        self = DeclarerTable(deal: board, game: game, vulnerability: vulnerability)
    }

    private mutating func put(_ card: Card, from seat: Seat) {
        do {
            try play.play(card, from: seat)
            paused = play.currentTrick.isEmpty && !play.isComplete
        } catch {
            assertionFailure("Illegal card in declarer practice")
        }
    }

    private mutating func defend() {
        while let seat = turn, seat == .east || seat == .west {
            guard let card = defenceCard(for: seat) else { return }
            put(card, from: seat)
            if turn == seat { return }
        }
    }

    private func defenceCard(for seat: Seat) -> Card? {
        let cards = play.legalCards
        let trump = game.trump
        if let lead = play.currentTrick.first {
            let best = play.currentTrick.dropFirst().reduce(lead) { $0.winning(against: $1, trump: trump) }
            if best.seat != seat.next.next {
                let winners = cards.filter { best.winning(against: Play(seat: seat, card: $0), trump: trump).seat == seat }
                if let cheapest = winners.min(by: { $0.rank.rawValue < $1.rank.rawValue }) { return cheapest }
            }
            let plain = cards.filter { $0.suit != trump }
            return (plain.isEmpty ? cards : plain).min { $0.rank.rawValue < $1.rank.rawValue }
        }
        let suits = Suit.allCases.filter { $0 != trump }.sorted { a, b in
            let left = cards.filter { $0.suit == a }.count
            let right = cards.filter { $0.suit == b }.count
            return left == right ? a.rawValue < b.rawValue : left > right
        }
        if history.isEmpty {
            for suit in suits {
                if let advice = LeadAdvice(hand: board[seat], suit: suit, game: game) { return advice.card }
            }
        }
        for suit in suits {
            let holding = cards.filter { $0.suit == suit }
            if let first = holding.first {
                return first.rank == .ace ? first : holding.last
            }
        }
        return cards.last
    }
}
