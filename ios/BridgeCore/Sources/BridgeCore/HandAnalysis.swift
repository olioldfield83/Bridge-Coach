/// Retrospective only. A complete legal history contains every starting card.
public struct HandAnalysis: Sendable {
    public enum Finding: Equatable, Sendable {
        case declinedWinner, cheaperWinner, keptHighCard, letPartnerWin, ruff, overruff, promoted
    }

    public struct Moment: Identifiable, Equatable, Sendable {
        public let id: Int
        public let finding: Finding
        public let play: Play
        public let alternative: Card?

        public var reconsider: Bool { finding == .declinedWinner || finding == .cheaperWinner }
    }

    public struct Round: Identifiable, Sendable {
        public let id: Int
        public let trick: CompletedTrick
        public let northSouth: Int
        public let eastWest: Int
        public let trumpsLeft: Int?
        public let ruffed: Bool
        public let moment: Moment?
    }

    public let game: AuctionContract
    public let defender: Seat?
    public let rounds: [Round]
    public let settledAt: Int
    public let made: Bool
    public let target: Int
    public let taken: Int
    public var openingCount: Int? {
        guard defender == nil else { return nil }
        return DeclarerPlan(dummy: cards(.north, before: 1), south: cards(.south, before: 1), trump: game.trump, target: target).count
    }
    public var moments: [Moment] { rounds.compactMap(\.moment) }
    public var priorities: [Moment] {
        let review = moments.filter(\.reconsider)
        let positives = moments.filter { !$0.reconsider }
        return Array(review.prefix(2)) + Array(positives.prefix(2))
    }

    init?(history: [CompletedTrick], game: PracticeGame, defender: Seat?) {
        let contract = AuctionContract(level: game.level, trump: game.trump, doubling: .undoubled, declarer: .south)
        self.init(history: history, contract: contract, defender: defender)
    }

    init?(history: [CompletedTrick], contract game: AuctionContract, defender: Seat?) {
        guard history.count == 13 else { return nil }
        let declaringNS = game.declarer == .north || game.declarer == .south
        self.game = game
        self.defender = defender
        let needed = game.level + 6
        var won = 0
        var played = Set<Card>()
        var details: [Round] = []
        for (index, trick) in history.enumerated() {
            if trick.winner == .north || trick.winner == .south { won += 1 }
            guard let winner = trick.plays.first(where: { $0.seat == trick.winner }) else { return nil }
            let ruffed = winner.card.suit == game.trump && trick.plays[0].card.suit != game.trump
            let last = trick.plays[3]
            let remaining = history[index...].flatMap(\.plays).filter { $0.seat == last.seat }.map(\.card)
            let moment = Self.inspect(index + 1, trick: trick, remaining: remaining, played: played,
                                      trump: game.trump, defender: defender, winner: winner, ruffed: ruffed)
            played.formUnion(trick.plays.map(\.card))
            let left = game.trump.map { suit in 13 - played.filter { $0.suit == suit }.count }
            details.append(Round(id: index + 1, trick: trick, northSouth: won, eastWest: index + 1 - won,
                                 trumpsLeft: left, ruffed: ruffed, moment: moment))
        }
        rounds = details
        let declarerWins = declaringNS ? won : 13 - won
        made = declarerWins >= needed
        let nsTarget = declaringNS ? needed : 14 - needed
        guard let settled = details.first(where: { $0.northSouth >= nsTarget || $0.eastWest >= 14 - nsTarget }) else { return nil }
        settledAt = settled.id
        target = defender == nil ? needed : 14 - needed
        taken = defender == nil ? declarerWins : 13 - declarerWins
    }

    public func cards(_ seat: Seat, before number: Int) -> [Card] {
        guard (1...13).contains(number) else { return [] }
        return rounds.dropFirst(number - 1).flatMap(\.trick.plays).filter { $0.seat == seat }.map(\.card).sorted {
            if $0.suit == $1.suit { return $0.rank.rawValue > $1.rank.rawValue }
            return $0.suit.rawValue < $1.suit.rawValue
        }
    }

    static func inspect(_ number: Int, trick: CompletedTrick, remaining: [Card], played: Set<Card>,
                        trump: Suit?, defender: Seat?, winner: Play, ruffed: Bool) -> Moment? {
        func controlled(_ seat: Seat) -> Bool {
            if let defender { return seat == defender }
            return seat == .north || seat == .south
        }
        let lead = trick.plays[0]
        let last = trick.plays[3]
        if controlled(last.seat) {
            let best = trick.plays[1...2].reduce(lead) { $0.winning(against: $1, trump: trump) }
            let follow = remaining.filter { $0.suit == lead.card.suit }
            let legal = follow.isEmpty ? remaining : follow
            let winners = legal.filter {
                best.winning(against: Play(seat: last.seat, card: $0), trump: trump).seat == last.seat
            }
            if let cheap = winners.min(by: { $0.rank.rawValue < $1.rank.rawValue }) {
                if best.seat == last.seat.next.next {
                    if trick.winner == best.seat {
                        return Moment(id: number, finding: .letPartnerWin, play: last, alternative: cheap)
                    }
                } else if trick.winner != last.seat {
                    return Moment(id: number, finding: .declinedWinner, play: last, alternative: cheap)
                } else if cheap != last.card {
                    return Moment(id: number, finding: .cheaperWinner, play: last, alternative: cheap)
                } else if winners.count > 1 && !ruffed {
                    let saved = winners.filter { $0 != cheap }.max { $0.rank.rawValue < $1.rank.rawValue }
                    return Moment(id: number, finding: .keptHighCard, play: last, alternative: saved)
                }
            }
        }
        guard controlled(winner.seat) else { return nil }
        if ruffed {
            let over = trick.plays.prefix { $0.seat != winner.seat }.contains {
                $0.card.suit == trump && $0.seat != winner.seat.next.next
            }
            return Moment(id: number, finding: over ? .overruff : .ruff, play: winner, alternative: nil)
        }
        let higher = Rank.allCases.filter { $0.rawValue > winner.card.rank.rawValue }
        if !higher.isEmpty && higher.allSatisfy({ played.contains(Card(winner.card.suit, $0)) }) {
            return Moment(id: number, finding: .promoted, play: winner, alternative: nil)
        }
        return nil
    }
}

public extension DeclarerTable {
    var analysis: HandAnalysis? { HandAnalysis(history: history, game: game, defender: nil) }
}

public extension DefenceTable {
    var analysis: HandAnalysis? { HandAnalysis(history: history, game: game, defender: position.seat) }
}
