/// An opening inventory, independent of the location of the defenders' cards.
public struct DeclarerPlan: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public let suit: Suit
        public let north: [Rank]
        public let south: [Rank]
        public let winners: Int
        public let gaps: [Rank]
        public let rounds: Int
        public let ruffCandidate: Bool
    }

    public let rows: [Row]
    public let reference: Seat?
    public let trump: Suit?
    public let target: Int
    public let outsideTrumps: Int
    public var suitTotal: Int {
        rows.reduce(0) { $0 + (trump == nil ? $1.winners : $1.gaps.count) }
    }
    public var count: Int { min(13, suitTotal) }
    public var toDevelop: Int {
        trump == nil ? max(0, target - count) : max(0, count - (13 - target))
    }

    init(dummy: [Card], south: [Card], game: PracticeGame) {
        let anchor = game.trump.map { suit -> Seat in
            let n = dummy.filter { $0.suit == suit }.count
            let s = south.filter { $0.suit == suit }.count
            return n > s ? .north : .south
        }
        outsideTrumps = game.trump.map { suit in 13 - (dummy + south).filter { $0.suit == suit }.count } ?? 0
        reference = anchor
        trump = game.trump
        target = game.level + 6
        rows = Suit.allCases.map { suit in
            func ranks(_ hand: [Card]) -> [Rank] {
                hand.filter { $0.suit == suit }.map(\.rank).sorted { $0.rawValue > $1.rawValue }
            }
            let n = ranks(dummy)
            let s = ranks(south)
            let held = Set(n + s)
            let highest = Rank.allCases.reversed()
            let run = highest.prefix { held.contains($0) }
            let length = anchor == .north ? n.count : s.count
            let opposite = anchor == .north ? s.count : n.count
            // Estimate one risk per missing high rank. With a near-even
            // trump split the long hand's remaining trumps are established.
            let outside = 13 - held.count
            let rounds = suit == game.trump ? min(length, (outside + 1) / 2) : length
            let gaps = highest.prefix(rounds).filter { !held.contains($0) }
            let shorterHasTrump = (anchor == .north ? south : dummy).contains { $0.suit == game.trump }
            let canRuff = game.trump != nil && suit != game.trump && shorterHasTrump
                && length > opposite && !gaps.isEmpty
            return Row(suit: suit, north: n, south: s, winners: min(run.count, max(n.count, s.count)),
                       gaps: gaps, rounds: rounds, ruffCandidate: canRuff)
        }
    }
}
