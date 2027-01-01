public enum PlayTechnique: String, CaseIterable, Sendable {
    case finesse = "Finesses"
    case entry = "Entries and unblocking"
    case establish = "Suit establishment"

    public var guide: String {
        switch self {
        case .finesse: "Lead towards a high card that could win if the missing honour sits with the defender who plays second."
        case .entry: "An entry lets you reach the hand with winners. Plan the crossing before cashing high cards in the short hand."
        case .establish: "Turn lower cards into winners by forcing out honours or exhausting the defenders’ cards. Keep a way back."
        }
    }

    public var drills: [TechniqueDrill] {
        switch self {
        case .finesse:
            return [
                TechniqueDrill(.spades, "A Q 6", "8 4 2",
                    "South leads the two and West plays low. Which card tries the finesse?",
                    ["Ace", "Queen", "Six"], "Queen",
                    "Play the queen. If West holds the king, East cannot beat it. If East has the king, the finesse loses."),
                TechniqueDrill(.diamonds, "7 5 3", "A Q 4",
                    "North leads low towards South’s queen. Which defender do you hope holds the king?",
                    ["West", "Either defender", "East"], "East",
                    "East plays before South. If East plays the king, take the ace. If East plays low, try the queen. West plays last and could beat it."),
                TechniqueDrill(.hearts, "A J 5", "K 6 2",
                    "From these starting cards, South cashed the king and North played the five. Both defenders followed low. South leads the two and West plays low. Which card finesses against the queen?",
                    ["Jack", "Ace"], "Jack",
                    "The jack wins if West holds the missing queen. The ace wins this trick but gives up the chance to catch West’s guarded queen by finesse.")
            ]
        case .entry:
            return [
                TechniqueDrill(.clubs, "K Q J 7", "A 2",
                    "South leads. There is no outside entry to North. How do you take all four top tricks?",
                    ["Lead the two first", "Cash the ace first"], "Cash the ace first",
                    "Play North’s seven under the ace. The two now takes you across to the king, queen and jack. Leading the two first leaves the ace blocking the suit."),
                TechniqueDrill(.hearts, "A", "K Q J 4",
                    "North is on lead. You need to reach South’s three honours after cashing the ace. What must you preserve?",
                    ["An outside entry to South", "An outside entry to North"], "An outside entry to South",
                    "Drop South’s four on the ace. North has no hearts left to lead, so you need a winner in another suit in South and a card to lead to it."),
                TechniqueDrill(.spades, "A 6", "7 3",
                    "North’s clubs will be winners after you lose a trick to the club ace. This ace is your only outside entry to North. What is the plan from South?",
                    ["Cross to the ace immediately", "Attack clubs first"], "Attack clubs first",
                    "Force out the club ace while you still have a way back to North. If you cash the spade ace first, the defenders may leave the clubs stranded.")
            ]
        case .establish:
            return [
                TechniqueDrill(.diamonds, "K Q J 10", "6 3",
                    "Which card must the defenders give up before all your remaining honours are high?",
                    ["Ace", "Nine", "Eight"], "Ace",
                    "Attack diamonds to force out the ace. If it takes the first round, three high diamonds remain. Keep an entry to North in case you need it."),
                TechniqueDrill(.clubs, "A K Q 6 2", "8 7 4",
                    "Five clubs are missing. Which split makes both small clubs winners after three top rounds?",
                    ["5–0", "4–1", "3–2"], "3–2",
                    "With three in one hand and two in the other, neither defender has a club after three rounds. A 4–1 split leaves one opposing club."),
                TechniqueDrill(.spades, "A K 7 5 4", "6 3 2",
                    "The defenders split 3–2. After two top rounds, how many more rounds must you play to exhaust their spades?",
                    ["None", "One", "Two"], "One",
                    "One defender still holds a spade. Concede a third round to set up two long cards, keeping an outside entry to North.")
            ]
        }
    }
}

public struct TechniqueDrill: Sendable {
    public let suit: Suit
    public let north: String
    public let south: String
    public let question: String
    public let choices: [String]
    public let answer: String
    public let explanation: String

    init(_ suit: Suit, _ north: String, _ south: String, _ question: String,
         _ choices: [String], _ answer: String, _ explanation: String) {
        self.suit = suit
        self.north = north
        self.south = south
        self.question = question
        self.choices = choices
        self.answer = answer
        self.explanation = explanation
    }
}

public struct TechniqueCue: Equatable, Sendable {
    public let technique: PlayTechnique
    public let suit: Suit
    public let destination: Seat
    public let message: String
}

extension DeclarerPlan {
    /// Skip the suit already in play. A cue describes a later possibility,
    /// never an instruction to play a particular card to the opening lead.
    public func cues(excluding lead: Suit) -> [TechniqueCue] {
        var result: [TechniqueCue] = []
        var entries: [TechniqueCue] = []
        for row in rows where row.suit != lead {
            for seat in [Seat.north, .south] {
                let here = seat == .north ? row.north : row.south
                let there = seat == .north ? row.south : row.north
                let name = seat == .north ? "North" : "South"
                let from = seat == .north ? "South" : "North"
                let defender = seat == .north ? "West" : "East"
                func add(_ technique: PlayTechnique, _ message: String) {
                    guard !result.contains(where: { $0.technique == technique }) else { return }
                    result.append(TechniqueCue(technique: technique, suit: row.suit, destination: seat, message: message))
                }
                if here.contains(.ace), here.contains(.queen), !(here + there).contains(.king),
                   there.contains(where: { $0.rawValue < Rank.ten.rawValue }), here.count + there.count <= 10 {
                    add(.finesse, "Lead low from \(from) towards \(name)’s ace and queen. If \(defender) plays low, try the queen. If \(defender) plays the king, take the ace. The other defender could hold the king.")
                }
                if here.contains(.ace), there.contains(where: { $0.rawValue < Rank.ten.rawValue }) {
                    entries.append(TechniqueCue(technique: .entry, suit: row.suit, destination: seat,
                        message: "A low card from \(from) to \(name)’s ace could get you to \(name). Check which winners you need to reach before using this entry."))
                }
                guard row.suit != trump else { continue }
                if here.starts(with: [.king, .queen, .jack]), !there.contains(.ace) {
                    add(.establish, "Attack \(name)’s sequence to force out the ace. Keep a way back to \(name) to cash any remaining winners.")
                } else if here.count >= 5, here.starts(with: [.ace, .king]), there.count >= 2,
                          there.allSatisfy({ $0.rawValue < Rank.ten.rawValue }), row.winners < here.count {
                    let out = 13 - here.count - there.count
                    let rounds = (out + 1) / 2
                    if rounds > 0 && rounds < here.count {
                        add(.establish, "If the outstanding cards split \(rounds)–\(out / 2), the defenders run out after \(rounds) rounds. You may need to lose the lead. Keep a way back to \(name)’s long cards.")
                    }
                }
            }
        }
        // Prefer a separate route to the long suit. Cashing its own ace
        // too early can use up the very entry we want to preserve.
        if let source = result.first(where: { $0.technique == .establish }),
           let crossing = entries.first(where: { $0.destination == source.destination && $0.suit != source.suit }) {
            result.append(crossing)
        } else if let entry = entries.first(where: { candidate in
            !result.contains(where: { $0.suit == candidate.suit })
        }) ?? entries.first {
            result.append(entry)
        }
        return result
    }
}
