public enum AuctionCall: Hashable, Sendable {
    case pass, double, redouble
    case bid(Int, Suit?)

    public init(_ bid: ResponseBid) {
        switch bid {
        case .pass: self = .pass
        case .suit(let level, let suit): self = .bid(level, suit)
        case .noTrump(let level): self = .bid(level, nil)
        }
    }

    init(opening: OpeningBid) {
        switch opening {
        case .pass: self = .pass
        case .one(let suit): self = .bid(1, suit)
        case .two(let suit): self = .bid(2, suit)
        case .oneNT: self = .bid(1, nil)
        case .twoNT: self = .bid(2, nil)
        }
    }

    public var title: String {
        switch self {
        case .pass: "Pass"
        case .double: "X"
        case .redouble: "XX"
        case .bid(let level, let suit): "\(level)" + (suit?.sign ?? "NT")
        }
    }

    public var spoken: String {
        switch self {
        case .pass: "Pass"
        case .double: "Double"
        case .redouble: "Redouble"
        case .bid(let level, let suit): "\(level) " + (suit?.singular ?? "no trump") + (level == 1 ? "" : "s")
        }
    }
}

public struct AuctionEntry: Equatable, Sendable {
    public let seat: Seat
    public let call: AuctionCall
}

public struct AuctionContract: Equatable, Sendable {
    public let level: Int
    public let trump: Suit?
    public let doubling: Doubling
    public let declarer: Seat
    public var lead: Seat { declarer.next }
    public var target: Int { level + 6 }
}

/// In-turn calls only. A complete auction without a contract is passed out.
public struct Auction: Sendable {
    public let dealer: Seat
    public private(set) var history: [AuctionEntry] = []
    public private(set) var turn: Seat?
    private var highest: AuctionEntry?
    private var doubling = Doubling.undoubled
    private var passes = 0

    public init(dealer: Seat) {
        self.dealer = dealer
        turn = dealer
    }

    private static let ladder: [AuctionCall] = (1...7).flatMap { level in
        Suit.allCases.reversed().map { AuctionCall.bid(level, $0) } + [.bid(level, nil)]
    }

    public var legalCalls: [AuctionCall] {
        guard let turn else { return [] }
        var calls: [AuctionCall] = [.pass]
        guard let highest, let index = Self.ladder.firstIndex(of: highest.call) else {
            return calls + Self.ladder
        }
        let ownSide = highest.seat == turn || highest.seat.next.next == turn
        if !ownSide && doubling == .undoubled { calls.append(.double) }
        if ownSide && doubling == .doubled { calls.append(.redouble) }
        return calls + Array(Self.ladder.dropFirst(index + 1))
    }

    @discardableResult
    public mutating func make(_ call: AuctionCall, by seat: Seat) -> Bool {
        guard turn == seat, legalCalls.contains(call) else { return false }
        let entry = AuctionEntry(seat: seat, call: call)
        history.append(entry)
        if call != .pass { passes = 0 }
        switch call {
        case .pass: passes += 1
        case .double: doubling = .doubled
        case .redouble: doubling = .redoubled
        case .bid:
            highest = entry
            doubling = .undoubled
        }
        turn = passes == (highest == nil ? 4 : 3) ? nil : seat.next
        return true
    }

    public var contract: AuctionContract? {
        guard turn == nil, let highest, case .bid(let level, let strain) = highest.call else { return nil }
        let first = history.first { entry in
            guard case .bid(_, let suit) = entry.call, suit == strain else { return false }
            return entry.seat == highest.seat || entry.seat == highest.seat.next.next
        }
        guard let first else { return nil }
        return AuctionContract(level: level, trump: strain, doubling: doubling, declarer: first.seat)
    }
}
