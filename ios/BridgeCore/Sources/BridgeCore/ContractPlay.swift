/// Continues a completed auction without dealing again or rotating the seats.
/// The learner plays both North–South hands when declaring, or South in defence.
public struct ContractPlay: Sendable {
    public let auction: Auction
    public let contract: AuctionContract
    public let vulnerability: Vulnerability
    private let board: Deal
    private var play: BoardPlay
    public private(set) var paused = false

    init?(deal: Deal, auction: Auction, vulnerability: Vulnerability) {
        guard deal.dealer == auction.dealer, let contract = auction.contract else { return nil }
        self.auction = auction
        self.contract = contract
        self.vulnerability = vulnerability
        board = deal
        play = BoardPlay(deal: deal, declarer: contract.declarer, trump: contract.trump)
        advance()
    }

    public var defending: Bool { contract.declarer == .east || contract.declarer == .west }
    public var dummy: Seat { contract.declarer.next.next }
    public var target: Int { defending ? 14 - contract.target : contract.target }
    public var taken: Int { defending ? play.defenderTricks : play.declarerTricks }
    public var history: [CompletedTrick] { play.history }
    public var turn: Seat? { paused ? nil : play.turn }
    public var legal: [Card] { paused ? [] : play.legalCards }
    public var current: [Play] {
        if paused || play.isComplete { return history.last?.plays ?? [] }
        return play.currentTrick
    }
    public var score: DuplicateScore? {
        try? play.score(level: contract.level, vulnerability: vulnerability, doubling: contract.doubling)
    }
    public var analysis: HandAnalysis? {
        HandAnalysis(history: history, contract: contract, defender: defending ? .south : nil)
    }
    public var plan: DeclarerPlan? {
        guard !defending, history.isEmpty, current.count == 1 else { return nil }
        return DeclarerPlan(dummy: play.remaining(for: .north), south: play.remaining(for: .south),
                            trump: contract.trump, target: target)
    }

    public func visible(_ seat: Seat) -> [Card]? {
        let exposed = !history.isEmpty || !play.currentTrick.isEmpty
        guard seat == .south || (!defending && seat == .north) || (seat == dummy && exposed) else { return nil }
        return play.remaining(for: seat)
    }

    public mutating func choose(_ card: Card) {
        guard let seat = turn, legal.contains(card) else { return }
        put(card, seat)
        advance()
    }

    public mutating func nextTrick() {
        guard paused else { return }
        paused = false
        advance()
    }

    public mutating func replay() {
        play = BoardPlay(deal: board, declarer: contract.declarer, trump: contract.trump)
        paused = false
        advance()
    }

    private mutating func put(_ card: Card, _ seat: Seat) {
        do {
            try play.play(card, from: seat)
            paused = play.currentTrick.isEmpty && !play.isComplete
        } catch {
            assertionFailure("Illegal contract play")
        }
    }

    private mutating func advance() {
        while !paused, let seat = play.turn {
            if seat == .south || (!defending && seat == .north) { return }
            let choice: Card?
            if history.isEmpty && play.currentTrick.isEmpty {
                choice = Defence.opening(hand: board[seat], trump: contract.trump)
            } else if seat == contract.declarer || seat == dummy {
                choice = DeclarerPolicy.choose(seat: seat, legal: play.legalCards,
                    opposite: play.remaining(for: seat.next.next), trump: contract.trump,
                    trick: play.currentTrick, played: history.flatMap(\.plays).map(\.card))
            } else {
                choice = Defence(seat: seat, legal: play.legalCards, dummy: play.remaining(for: dummy),
                    trump: contract.trump, trick: play.currentTrick, past: history.map(\.plays),
                    declarer: contract.declarer).choose()
            }
            guard let choice else { return }
            put(choice, seat)
            if play.turn == seat && !paused { return }
        }
    }
}
