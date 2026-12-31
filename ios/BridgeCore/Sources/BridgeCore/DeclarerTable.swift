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
