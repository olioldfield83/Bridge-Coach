/// Guided deals are selected for a complete teaching sequence. Each recommendation
/// uses that player's hand and the preceding calls. Future calls stay private.
public struct AuctionPractice: Sendable {
    public struct Step: Sendable {
        public let call: AuctionCall
        public let reason: String
        public let alternative: AuctionCall?

        init(takeout advice: TakeoutAdvice) {
            func convert(_ action: TakeoutCall) -> AuctionCall {
                switch action {
                case .double: .double
                case .bid(let bid): AuctionCall(bid)
                }
            }
            call = convert(advice.recommended)
            reason = advice.explanation
            alternative = advice.alternative.map(convert)
        }

        init(_ call: AuctionCall, _ reason: String, alternative: AuctionCall? = nil) {
            self.call = call
            self.reason = reason
            self.alternative = alternative
        }
    }

    private let board: Deal
    public var hand: Hand { board[.south] }
    public let vulnerability: Vulnerability
    public private(set) var auction: Auction
    public private(set) var attempt: AuctionCall?
    public private(set) var review: [Step] = []
    private let line: [Step]

    public init?(deal: Deal, vulnerability: Vulnerability) {
        let dealer = deal.dealer
        guard let opening = OpeningAdvice(deal[dealer]), opening.recommended != .pass else { return nil }
        let continuation: [Step]?
        var defending = false
        switch dealer {
        case .north, .south:
            continuation = Self.partnership(opening, opener: deal[dealer], partner: deal[dealer.next.next])
        case .east, .west:
            // Also offer uncontested East–West contracts when both defenders
            // have modest, flat hands. South still makes every South call.
            if [Seat.north, .south].allSatisfy({ seat in
                let hand = HandEvaluation(deal[seat])
                return hand.highCardPoints <= 9 && hand.isBalanced && hand.shape[0] <= 4
            }) {
                defending = true
                continuation = Self.partnership(opening, opener: deal[dealer], partner: deal[dealer.next.next])
            } else {
                continuation = Self.compete(opening.recommended, bidder: deal[dealer.next],
                                            partner: deal[dealer.next.next.next], risk: vulnerability)
            }
        }
        guard let continuation else { return nil }
        var simulation = Auction(dealer: dealer)
        var steps: [Step] = []
        var actions = [Step(AuctionCall(opening: opening.recommended), opening.explanation,
                            alternative: opening.alternative.map { AuctionCall(opening: $0) })] + continuation
        while let seat = simulation.turn {
            let step: Step
            let northSouth = seat == .north || seat == .south
            if defending && northSouth {
                step = Step(.pass, "With a balanced hand, at most nine points and no five-card suit, pass and prepare to defend.")
            } else if simulation.history.isEmpty || northSouth || defending {
                step = actions.isEmpty ? Step(.pass, "Partner has placed the contract. No further bid is needed in this sequence.") : actions.removeFirst()
            } else {
                step = Step(.pass, "The opponents do not compete further in this exercise.")
            }
            guard simulation.make(step.call, by: seat) else { return nil }
            steps.append(step)
        }
        guard actions.isEmpty, simulation.history.contains(where: { $0.seat == .south }) else { return nil }
        board = deal
        self.vulnerability = vulnerability
        line = steps
        auction = Auction(dealer: dealer)
        advance()
    }

    static func partnership(_ start: OpeningAdvice, opener: Hand, partner: Hand) -> [Step]? {
        let opening = start.recommended
        guard let reply = ResponseAdvice(opening: opening, hand: partner) else { return nil }
        let response = reply.recommended
        var steps = [Step(AuctionCall(response), reply.explanation,
                          alternative: reply.alternative.map { AuctionCall($0) })]
        if response == .pass || response == .noTrump(3) { return steps }
        if case .suit(4, let suit) = response, suit.major { return steps }
        if case .two(let suit) = opening, suit != .clubs { return steps }
        // Finish only those strong-club auctions with a clear no-trump game.
        if opening == .two(.clubs) {
            let points = reply.evaluation.highCardPoints
            guard reply.evaluation.isBalanced, reply.evaluation.shape[0] == 4,
                  partner.ranks(in: .hearts).count < 4, partner.ranks(in: .spades).count < 4,
                  (2...5).contains(points), start.evaluation.highCardPoints <= 27,
                  let strong = RebidAdvice(hand: opener, response: response) else { return nil }
            steps.append(Step(AuctionCall(strong.recommended), strong.explanation))
            if strong.recommended == .noTrump(2) {
                steps.append(Step(.bid(3, nil), "Partner shows 23–24 balanced. Your \(points) points bring the partnership to at least 25. Bid game in no trumps."))
            }
            return steps
        }
        guard let rebid = RebidAdvice(hand: opener, response: response) else { return nil }
        steps.append(Step(AuctionCall(rebid.recommended), rebid.explanation,
                          alternative: rebid.alternative.map { AuctionCall($0) }))
        let points = reply.evaluation.highCardPoints
        switch (opening, response, rebid.recommended) {
        case (_, _, .pass), (_, _, .suit(4, _)):
            return steps
        case (.oneNT, .suit(2, .clubs), .suit(2, let suit)),
             (.twoNT, .suit(3, .clubs), .suit(3, let suit)):
            let fit = suit.major && partner.ranks(in: suit).count >= 4
            // Opener may still have four spades after showing hearts.
            if !fit && suit == .hearts && partner.ranks(in: .spades).count >= 4 { return nil }
            let invite = opening == .oneNT && points < 13
            let call: AuctionCall = fit ? .bid(invite ? 3 : 4, suit) : .bid(invite ? 2 : 3, nil)
            let shape = fit ? "Stayman found a major fit." : "There is no major fit to play in."
            steps.append(Step(call, shape + (invite ? " With 11–12 points, invite game." : " You have enough for game.")))
            if invite {
                let accept = start.evaluation.highCardPoints == 14
                steps.append(Step(accept ? .bid(fit ? 4 : 3, fit ? suit : nil) : .pass,
                                  accept ? "Accept the invitation with a maximum weak no trump." : "We accept this invitation with 14. Stop below game."))
            }
        case (.oneNT, _, .noTrump(3)):
            break
        case (.one(let first), .suit(let level, let suit), .suit(let raised, let trump))
            where suit == trump && trump.major:
            let minimum: Int
            if first == suit && level == 2 && raised == 3 { minimum = 9 }
            else if first != suit && level == 1 && raised == 3 { minimum = 9 }
            else if first != suit && level == 1 && raised == 2 {
                guard points <= 9 || points >= 13 else { return nil }
                minimum = 13
            } else { return nil }
            let game = points >= minimum
            steps.append(Step(game ? .bid(4, suit) : .pass, "You have a major fit and \(points) points. " +
                              (game ? "You meet our \(minimum)-point threshold for game here." : "You are below our \(minimum)-point game threshold here.")))
        case (.one, .noTrump(1), .noTrump(2)):
            steps.append(Step(points >= 9 ? .bid(3, nil) : .pass, "Partner invites game. Accept with the maximum nine points for your 1NT reply."))
        case (.one, _, .noTrump(3)):
            guard reply.evaluation.isBalanced else { return nil }
        case (.one, .suit(let level, _), .noTrump(let target)):
            guard reply.evaluation.isBalanced, reply.evaluation.shape[0] == 4 else { return nil }
            let minimum = target == level ? 15 : 17
            guard points + minimum != 24 else { return nil }
            let game = points + minimum >= 25
            steps.append(Step(game ? .bid(3, nil) : .pass, "Partner shows \(minimum)–\(minimum + 1) balanced. " +
                              (game ? "You can count at least 25 points together." : "Even the maximum leaves you short of 25.")))
        default: return nil
        }
        return steps
    }

    static func compete(_ opening: OpeningBid, bidder: Hand, partner: Hand,
                                risk: Vulnerability) -> [Step]? {
        guard case .one(let suit) = opening,
              let action = TakeoutAdvice(hand: bidder, auction: .direct(suit), vulnerability: risk) else { return nil }
        switch action.recommended {
        case .double:
            guard let reply = TakeoutAdvice(hand: partner, auction: .afterPartnerDouble(suit), vulnerability: risk),
                  case .bid(let bid) = reply.recommended, bid != .suit(2, suit),
                  let rebid = TakeoutAdvice(hand: bidder, auction: .rebid(opening: suit, reply: bid), vulnerability: risk)
            else { return nil }
            var line = [Step(takeout: action), Step(takeout: reply), Step(takeout: rebid)]
            // Only close auctions with a known ending. A new suit or a strong
            // NT rebid after a forced suit reply needs further judgement.
            switch (bid, rebid.recommended) {
            case (_, .bid(.pass)), (_, .bid(.noTrump(3))), (_, .bid(.suit(4, _))):
                return line
            case (.noTrump(1), .bid(.noTrump(2))):
                let maximum = HandEvaluation(partner).highCardPoints == 9
                line.append(Step(maximum ? .bid(3, nil) : .pass, "Partner invites game. Accept with nine at the top of the 6–9 range."))
            case (.suit(let level, let major), .bid(.suit(let raised, let strain)))
                where major.major && major == strain && raised == level + 1:
                let points = HandEvaluation(partner).highCardPoints
                guard points <= 5 else { return nil }
                line.append(Step(.pass, "Partner invites with 16–18. Your five points or fewer leave game out of reach."))
            default: return nil
            }
            return line
        case .bid(.suit(1, let overcall)):
            guard HandEvaluation(bidder).highCardPoints <= 14,
                  let reply = CompetitiveAdvice(hand: partner, auction: .advance(opening: suit, overcall: overcall), vulnerability: risk),
                  reply.recommended == .pass || reply.recommended == .suit(2, overcall) else { return nil }
            return [Step(takeout: action), Step(AuctionCall(reply.recommended), reply.explanation,
                                                 alternative: reply.alternative.map { AuctionCall($0) })]
        default: return nil
        }
    }

    public static func deal() -> AuctionPractice {
        while true {
            let dealer = Seat.allCases.randomElement() ?? .south
            if let round = AuctionPractice(deal: Deal.random(dealer: dealer),
                                           vulnerability: Vulnerability.allCases.randomElement() ?? .neither) {
                // Keep short auctions occasional so South usually faces multiple decisions.
                if round.line.count >= 8 || dealer == .east || Int.random(in: 0..<5) == 0 { return round }
            }
        }
    }

    public var feedback: Step? {
        guard attempt != nil, auction.turn != nil else { return nil }
        return line[auction.history.count]
    }

    public mutating func choose(_ call: AuctionCall) {
        guard attempt == nil, auction.turn == .south, auction.legalCalls.contains(call) else { return }
        attempt = call
    }

    /// Deliberately leave coached play before inspecting another player's cards.
    public func explore() -> FreeAuction {
        var table = FreeAuction(deal: board, vulnerability: vulnerability)
        table.auction = auction
        if let attempt { table.auction.make(attempt, by: .south) }
        return table
    }

    public mutating func retry() { attempt = nil }

    public mutating func proceed() {
        guard let step = feedback, auction.make(step.call, by: .south) else { return }
        review.append(step)
        attempt = nil
        advance()
    }

    private mutating func advance() {
        while let seat = auction.turn, seat != .south {
            guard auction.make(line[auction.history.count].call, by: seat) else { return }
        }
    }

    public mutating func restart() {
        auction = Auction(dealer: auction.dealer)
        review = []
        attempt = nil
        advance()
    }
}

public struct FreeAuction: Sendable {
    private let board: Deal
    public let vulnerability: Vulnerability
    public fileprivate(set) var auction: Auction
    public var hand: Hand? { auction.turn.map { board[$0] } }

    public init(deal: Deal, vulnerability: Vulnerability) {
        board = deal
        self.vulnerability = vulnerability
        auction = Auction(dealer: deal.dealer)
    }

    public static func deal() -> FreeAuction {
        FreeAuction(deal: Deal.random(dealer: Seat.allCases.randomElement() ?? .south),
                    vulnerability: Vulnerability.allCases.randomElement() ?? .neither)
    }

    public mutating func choose(_ call: AuctionCall) {
        if let seat = auction.turn { auction.make(call, by: seat) }
    }

    public mutating func restart() { auction = Auction(dealer: board.dealer) }
}

public extension AuctionPractice {
    var contractPlay: ContractPlay? {
        ContractPlay(deal: board, auction: auction, vulnerability: vulnerability)
    }
}

public extension FreeAuction {
    var contractPlay: ContractPlay? {
        ContractPlay(deal: board, auction: auction, vulnerability: vulnerability)
    }
}
