/// Specified auction contexts, not an inference about three hidden hands.
/// The bids follow our weak no-trump, natural-response agreement.
public enum AdvancedPosition: CaseIterable, Sendable {
    case denyMajors, showHearts, showSpades
    case overHeart, overSpade
    case askHearts, askClubs
    case keyCards, sideKings, quantitative

    public var prompt: String {
        switch self {
        case .denyMajors: "North opens 1NT. You ask with 2♣ and North replies 2♦. Opponents pass. Your next call?"
        case .showHearts: "North opens 1NT. You bid 2♣ and North shows hearts with 2♥. Opponents pass. Your next call?"
        case .showSpades: "North opens 1NT. You bid 2♣ and North replies 2♠. Opponents pass. Your next call?"
        case .overHeart: "North opens 1♦ and East overcalls 1♥. How do you show your spades?"
        case .overSpade: "North opens 1♣ and East overcalls 1♠. How do you show your hearts?"
        case .askHearts: "North opens 1♦, you respond 1♠ and North rebids 2♣. Opponents pass. How do you continue towards game?"
        case .askClubs: "North opens 1♥, you respond 1♠ and North rebids 2♦. Opponents pass. How do you continue towards game?"
        case .keyCards: "Spades are agreed. North bids 4NT using Roman Key Card Blackwood (1430). East passes. Your reply?"
        case .sideKings: "Spades are agreed. After your 1430 reply, North knows all five key cards and the ♠Q are held between you. North bids 5NT for specific kings. East passes. Your reply?"
        case .quantitative: "You opened 1NT (12–14). North raises directly to 4NT. Both opponents pass. Do you accept the slam invitation?"
        }
    }

    var options: [TakeoutCall] {
        switch self {
        case .denyMajors, .showHearts, .showSpades:
            return [.bid(.noTrump(2)), .bid(.suit(3, .hearts)), .bid(.suit(3, .spades)),
                    .bid(.noTrump(3)), .bid(.suit(4, .hearts)), .bid(.suit(4, .spades)), .pass]
        case .overHeart: return [.double, .bid(.suit(1, .spades)), .bid(.noTrump(1)), .pass]
        case .overSpade: return [.double, .bid(.suit(2, .hearts)), .bid(.noTrump(1)), .pass]
        case .askHearts, .askClubs:
            let fourth: ResponseBid = self == .askHearts ? .suit(2, .hearts) : .suit(3, .clubs)
            return [.bid(fourth), .bid(.suit(2, .spades)), .bid(.noTrump(2)), .bid(.noTrump(3)), .pass]
        case .keyCards, .sideKings:
            let level = self == .keyCards ? 5 : 6
            return Suit.allCases.reversed().map { .bid(.suit(level, $0)) } + [.pass]
        case .quantitative: return [.bid(.suit(5, .clubs)), .bid(.noTrump(6)), .pass]
        }
    }
}

public struct AdvancedPractice: Sendable {
    public let position: AdvancedPosition
    public let hand: Hand
    public let recommended: TakeoutCall
    public let explanation: String
    public var choices: [TakeoutCall] { position.options }
    public private(set) var answer: TakeoutCall?

    public init?(hand: Hand, position: AdvancedPosition) {
        self.hand = hand
        self.position = position
        let value = HandEvaluation(hand)
        let points = value.highCardPoints
        let spades = hand.ranks(in: .spades).count
        let hearts = hand.ranks(in: .hearts).count
        let detail: String
        switch position {
        case .denyMajors, .showHearts, .showSpades:
            guard value.isBalanced, value.shape[0] == 4, max(spades, hearts) == 4,
                  (11...15).contains(points) else { return nil }
            let game = points >= 13
            let strength = "Together you have \(points + 12)–\(points + 14) points. " +
                (game ? "Bid game." : "Invite game with 11–12.")
            // Hearts first does not deny four spades. Leave that continuation out.
            if position == .showHearts && hearts < 4 { return nil }
            if position == .showHearts || (position == .showSpades && spades == 4) {
                let suit = position == .showHearts ? Suit.hearts : .spades
                recommended = .bid(.suit(game ? 4 : 3, suit))
                detail = "Stayman found at least eight \(suit.singular)s. " + strength
            } else {
                recommended = .bid(.noTrump(game ? 3 : 2))
                detail = (position == .denyMajors ? "The artificial diamond reply denies both majors. " :
                    "North would show hearts first with both majors. Your hearts have no four-card match. ") + strength
            }
        case .overHeart, .overSpade:
            let showingSpades = position == .overHeart
            let length = showingSpades ? spades : hearts
            let minimum = showingSpades ? 6 : 8
            guard (minimum...12).contains(points), (4...5).contains(length),
                  value.shape[0] == length, (showingSpades ? hearts : spades) <= 3,
                  hand.ranks(in: showingSpades ? .diamonds : .clubs).count <= 3 else { return nil }
            if length == 4 {
                recommended = .double
                detail = "Partner opened, so this is a negative double. It shows four \(showingSpades ? "spades" : "hearts") here. A natural bid in that major would promise five."
            } else if showingSpades {
                recommended = .bid(.suit(1, .spades))
                detail = "Show five spades naturally at the one level. Double would show exactly four spades."
            } else {
                guard points >= 10 else { return nil }
                recommended = .bid(.suit(2, .hearts))
                detail = "You have five hearts and at least the ten points our partnership requires for a natural two-level change of suit."
            }
        case .askHearts, .askClubs:
            let fourth = position == .askHearts ? Suit.hearts : .clubs
            let holding = hand.ranks(in: fourth)
            let consistent = position == .askHearts
                ? hand.ranks(in: .clubs).count <= 3 && hearts == 3
                : hearts == 2 && holding.count <= spades
            guard (13...15).contains(points), value.isBalanced, (4...5).contains(spades),
                  value.shape[0] == spades, holding.count >= 3,
                  hand.ranks(in: .diamonds).count <= 3,
                  consistent else { return nil }
            if holding.contains(.ace) || holding.contains(.king) {
                guard spades == 4 else { return nil }
                recommended = .bid(.noTrump(3))
                detail = "You have game values, only four spades and a stopper in \(fourth.singular)s. Describe the hand naturally with 3NT."
            } else {
                guard !holding.contains(where: { $0.highCardPoints > 0 }) else { return nil }
                recommended = .bid(.suit(position == .askHearts ? 2 : 3, fourth))
                detail = "You lack a \(fourth.singular) stop. The fourth suit asks for more information, including a possible stop or spade support. " +
                    (position == .askHearts ? "At the two level it forces a reply. With your strength, keep going to game." : "At the three level it forces to game.")
            }
        case .keyCards, .sideKings:
            guard spades >= 4, (8...21).contains(points), value.shape[3] > 0 else { return nil }
            let reply: Suit
            if position == .keyCards {
                let trumps = hand.ranks(in: .spades)
                let aces = hand.cards.filter { $0.rank == .ace }.count
                let count = aces + (trumps.contains(.king) ? 1 : 0)
                let total = "Aces: \(aces). The ♠K " + (trumps.contains(.king) ? "adds one." : "is absent.") +
                    " Key cards: \(count). "
                switch count {
                case 1, 4:
                    reply = .clubs
                    detail = total + "In 1430, 5♣ shows one or four."
                case 0, 3:
                    reply = .diamonds
                    detail = total + "In 1430, 5♦ shows zero or three."
                default:
                    let queen = trumps.contains(.queen)
                    reply = queen ? .spades : .hearts
                    detail = total + "With two or five, " + (queen ? "5♠ shows the ♠Q." : "5♥ denies the ♠Q.")
                }
                recommended = .bid(.suit(5, reply))
            } else {
                let sideSuits: [Suit] = [.clubs, .diamonds, .hearts]
                reply = sideSuits.first { hand.ranks(in: $0).contains(.king) } ?? .spades
                recommended = .bid(.suit(6, reply))
                detail = "The ♠K already counts as a key card. " + (reply == .spades
                    ? "You have no side king, so return to 6♠."
                    : "Show your cheapest side king, the \(reply.sign)K, by bidding 6\(reply.sign).")
            }
        case .quantitative:
            guard (points == 12 || points == 14), value.shape[0] == 4, value.isBalanced else { return nil }
            recommended = points == 12 ? .pass : .bid(.noTrump(6))
            detail = "Neither player has agreed a suit. Direct 4NT invites 6NT with about 19–20 points opposite a weak no trump. " +
                (points == 12 ? "A minimum gives at most 32 together. Decline." : "Your maximum brings the total to at least 33. Accept.")
        }
        explanation = "\(points) HCP. " + detail
    }

    public static func deal() -> Self {
        // Select the auction first so less frequent shapes also get a turn.
        let position = AdvancedPosition.allCases.randomElement() ?? .keyCards
        var reserve: AdvancedPractice?
        for _ in 0..<256 {
            let hand = Deal.random(dealer: .south)[.south]
            if let exercise = Self(hand: hand, position: position) { return exercise }
            if reserve == nil { reserve = Self(hand: hand, position: .keyCards) }
        }
        if let reserve { return reserve }
        // Keep the drill responsive even when a rare shape fails to turn up.
        // South receives four spades and one ace from this ordered pack.
        return Self(hand: Deck().deal(dealer: .east)[.south], position: .keyCards)!
    }

    public mutating func choose(_ call: TakeoutCall) {
        guard answer == nil, choices.contains(call) else { return }
        answer = call
    }

    public mutating func retry() { answer = nil }
}
