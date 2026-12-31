public struct TrickReview: Identifiable, Sendable {
    public enum Finding: Equatable, Sendable {
        case duck, higherThanNeeded, economicalWin, ruff, won, lost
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
            if before.seat != last.seat.next.next {
                let following = remaining.filter { $0.suit == lead.card.suit }
                let legal = following.isEmpty ? remaining : following
                let winners = legal.filter {
                    before.winning(against: Play(seat: last.seat, card: $0), trump: trump).seat == last.seat
                }
                let seat = last.seat == .north ? "dummy" : "South"
                if let cheapest = winners.min(by: { $0.rank.rawValue < $1.rank.rawValue }) {
                    if last.seat != trick.winner {
                        finding = .duck
                        explanation = "Playing last from \(seat), you played the \(Self.name(last.card)). The \(Self.name(cheapest)) could win immediately. Was ducking part of a plan to cut communications?"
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
            finding = .ruff
            explanation = (ours ? "You" : "The defenders") + " won by ruffing with the \(Self.name(winner.card)). A trump beats any card of the suit led here."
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
