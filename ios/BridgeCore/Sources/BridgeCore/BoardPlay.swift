public struct Play: Equatable, Sendable {
    public let seat: Seat
    public let card: Card
}

public struct CompletedTrick: Equatable, Sendable {
    public let plays: [Play]
    public let winner: Seat

    // The board constructs this only after four legal plays.
    fileprivate init(_ plays: [Play], trump: Suit?) {
        self.plays = plays
        winner = plays.dropFirst().reduce(plays[0]) { $0.winning(against: $1, trump: trump) }.seat
    }
}

extension Play {
    func winning(against candidate: Play, trump: Suit?) -> Play {
        if candidate.card.suit == card.suit {
            return candidate.card.rank.rawValue > card.rank.rawValue ? candidate : self
        }
        return candidate.card.suit == trump ? candidate : self
    }
}

public enum PlayError: Error, Equatable {
    case boardComplete
    case wrongTurn
    case cardNotHeld
    case mustFollowSuit(Suit)
}

/// One board after the auction. The seat playing dummy's card is dummy.
public struct BoardPlay: Equatable, Sendable {
    public let declarer: Seat
    public let trump: Suit?  // nil means no trumps
    public private(set) var turn: Seat?
    public private(set) var currentTrick: [Play] = []
    public private(set) var history: [CompletedTrick] = []
    private var hands: [[Card]]

    public init(deal: Deal, declarer: Seat, trump: Suit?) {
        self.declarer = declarer
        self.trump = trump
        turn = declarer.next
        hands = Seat.allCases.map { deal[$0].cards }
    }

    public var isComplete: Bool { turn == nil }
    public var declarerTricks: Int {
        history.filter { $0.winner == declarer || $0.winner == declarer.next.next }.count
    }
    public var defenderTricks: Int { history.count - declarerTricks }

    public func remaining(for seat: Seat) -> [Card] { hands[seat.rawValue] }

    public var requiredSuit: Suit? {
        guard let turn, let led = currentTrick.first?.card.suit,
              remaining(for: turn).contains(where: { $0.suit == led }) else { return nil }
        return led
    }

    public var legalCards: [Card] {
        guard let turn else { return [] }
        let cards = remaining(for: turn)
        guard let requiredSuit else { return cards }
        return cards.filter { $0.suit == requiredSuit }
    }

    public mutating func play(_ card: Card, from seat: Seat) throws {
        guard let turn else { throw PlayError.boardComplete }
        guard turn == seat else { throw PlayError.wrongTurn }
        guard let index = hands[seat.rawValue].firstIndex(of: card) else {
            throw PlayError.cardNotHeld
        }
        if let requiredSuit, card.suit != requiredSuit {
            throw PlayError.mustFollowSuit(requiredSuit)
        }

        hands[seat.rawValue].remove(at: index)
        currentTrick.append(Play(seat: seat, card: card))
        if currentTrick.count == 4 {
            let trick = CompletedTrick(currentTrick, trump: trump)
            history.append(trick)
            currentTrick.removeAll()
            self.turn = history.count == 13 ? nil : trick.winner
        } else {
            self.turn = seat.next
        }
    }
}
