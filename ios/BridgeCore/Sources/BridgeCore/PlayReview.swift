public struct TrickReview: Identifiable, Sendable {
    public enum Finding: Equatable, Sendable {
        case duck, higherThanNeeded, economicalWin, ruff, overruff, overtake, won, lost
    }

    public let id: Int
    public let trick: CompletedTrick
    public let finding: Finding
    public let explanation: String

    init(number: Int, trick: CompletedTrick, trump: Suit?, remaining: [Card]) {
        id = number
        self.trick = trick
        let lead = trick.plays[0]
        let last = trick.plays[3]
        if last.seat == .south || last.seat == .north {
            let before = trick.plays[1...2].reduce(lead) { $0.winning(against: $1, trump: trump) }
            let following = remaining.filter { $0.suit == lead.card.suit }
            let legal = following.isEmpty ? remaining : following
            if before.seat == last.seat.next.next {
                if trick.winner == last.seat && legal.contains(where: {
                    before.winning(against: Play(seat: last.seat, card: $0), trump: trump).seat == before.seat
                }) {
                    finding = .overtake
                    explanation = "Your side was already winning with the \(Self.name(before.card)). You took the lead with the \(Self.name(last.card)). Did you need to change hands or unblock a suit? Otherwise you could keep the winner."
                    return
                }
            } else if last.card.suit != trump || lead.card.suit == trump || trick.winner != last.seat {
                let winners = legal.filter {
                    before.winning(against: Play(seat: last.seat, card: $0), trump: trump).seat == last.seat
                }
                let seat = last.seat == .north ? "dummy" : "South"
                if let cheapest = winners.min(by: { $0.rank.rawValue < $1.rank.rawValue }) {
                    if last.seat != trick.winner {
                        finding = .duck
                        explanation = "Playing last from \(seat), you played the \(Self.name(last.card)). The \(Self.name(cheapest)) could win immediately. Did you want to preserve a trump, an entry or break the defenders’ communications?"
                        return
                    }
                    if cheapest != last.card {
                        finding = .higherThanNeeded
                        explanation = "The \(Self.name(last.card)) won from \(seat). The \(Self.name(cheapest)) would also win in fourth seat. Consider saving the higher card unless you need to unblock."
                        return
                    }
                    if winners.count > 1 {
                        finding = .economicalWin
                        explanation = "You won from \(seat) with the lowest winning card, the \(Self.name(last.card)). That saved a higher card for later."
                        return
                    }
                }
            }
        }
        let winner = trick.plays.first { $0.seat == trick.winner } ?? lead
        let ours = trick.winner == .north || trick.winner == .south
        if winner.card.suit == trump && lead.card.suit != trump {
            let earlier = trick.plays.prefix { $0.seat != winner.seat }
            let overruff = earlier.contains { $0.card.suit == trump && $0.seat != winner.seat.next.next }
            finding = overruff ? .overruff : .ruff
            let side = ours ? "You" : "The defenders"
            if overruff {
                explanation = side + " overruffed with the \(Self.name(winner.card)). The higher trump wins even though a lower trump was played first."
            } else {
                explanation = side + " won by ruffing with the \(Self.name(winner.card)). " +
                    (ours ? "Consider how many trumps you still need for ruffs and entries." : "Could you have drawn trumps first without losing a ruff you needed?")
            }
        } else {
            finding = ours ? .won : .lost
            explanation = "The \(Self.name(winner.card)) won. " + (ours ? "Your side retained or gained the lead." : "The defenders took this trick.")
        }
    }

    private static func name(_ card: Card) -> String {
        let rank: String
        switch card.rank {
        case .ace: rank = "ace"
        case .king: rank = "king"
        case .queen: rank = "queen"
        case .jack: rank = "jack"
        case .ten: rank = "ten"
        case .nine: rank = "nine"
        case .eight: rank = "eight"
        case .seven: rank = "seven"
        case .six: rank = "six"
        case .five: rank = "five"
        case .four: rank = "four"
        case .three: rank = "three"
        case .two: rank = "two"
        }
        return "\(rank) of \(card.suit.singular)s"
    }
}

public extension DeclarerTable {
    /// A completed history contains every card. For the last player, their card
    /// here plus their later plays reconstruct exactly their holding at the time.
    var review: [TrickReview] {
        let tricks = history
        guard tricks.count == 13 else { return [] }
        return tricks.indices.map { index in
            let trick = tricks[index]
            let seat = trick.plays[3].seat
            let remaining = tricks[index...].flatMap(\.plays).filter { $0.seat == seat }.map(\.card)
            return TrickReview(number: index + 1, trick: trick, trump: game.trump, remaining: remaining)
        }
    }
}
