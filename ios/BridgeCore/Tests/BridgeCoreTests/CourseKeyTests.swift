import BridgeCore
import Testing

// Reference the same bidding contexts as the published questions. Check each
// fixed answer for consistency with the engines used by the random trainers.
@Test func courseMatchesPracticeEngines() throws {
    for unit in CourseUnit.all.prefix(9) {
        for item in unit.exercises {
            let hand = try holding(item.holding.joined(separator: " "))
            let result = recommendation(item.id, hand)
            #expect(result == item.answer, "Exercise \(item.id)")
        }
    }
}

private func recommendation(_ id: String, _ hand: Hand) -> String? {
    switch id {
    case "1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "1.7", "1.8", "1.9", "1.10":
        return String(HandEvaluation(hand).highCardPoints)
    case "2.1", "2.2", "2.3", "2.4", "2.5":
        return HandEvaluation(hand).shape.map { String($0) }.joined(separator: "–")
    case "2.6", "2.7", "2.8", "2.9", "2.10":
        return String(HandEvaluation(hand).ruleOf20)
    case "3.1", "3.2", "3.3", "3.4", "3.5", "3.6", "3.7", "3.8", "3.9", "3.10":
        return OpeningAdvice(hand)?.recommended.title
    case "4.1", "4.2", "4.3", "4.4", "4.5", "4.6", "4.7", "4.8", "4.9", "4.10":
        return ResponseAdvice(opening: .oneNT, hand: hand)?.recommended.title
    case "5.1", "5.3", "5.9":
        return ResponseAdvice(opening: .one(.hearts), hand: hand)?.recommended.title
    case "5.2", "5.6", "5.7":
        return ResponseAdvice(opening: .one(.spades), hand: hand)?.recommended.title
    case "5.4", "5.8":
        return ResponseAdvice(opening: .one(.diamonds), hand: hand)?.recommended.title
    case "5.5", "5.10":
        return ResponseAdvice(opening: .one(.clubs), hand: hand)?.recommended.title
    case "6.1", "6.3":
        return RebidAdvice(hand: hand, response: .suit(1, .hearts))?.recommended.title
    case "6.2":
        return RebidAdvice(hand: hand, response: .suit(1, .spades))?.recommended.title
    case "6.4", "6.5", "6.6":
        return RebidAdvice(hand: hand, response: .suit(2, .clubs))?.recommended.title
    case "6.7", "6.8":
        return RebidAdvice(hand: hand, response: .noTrump(2))?.recommended.title
    case "6.9":
        return RebidAdvice(hand: hand, response: .suit(2, .spades))?.recommended.title
    case "6.10":
        return RebidAdvice(hand: hand, response: .suit(3, .hearts))?.recommended.title
    case "7.1":
        return CompetitiveAdvice(hand: hand, auction: .direct(.hearts), vulnerability: .eastWest)?.recommended.title
    case "7.2", "7.10":
        return CompetitiveAdvice(hand: hand, auction: .direct(.diamonds), vulnerability: .both)?.recommended.title
    case "7.3", "7.8":
        return CompetitiveAdvice(hand: hand, auction: .direct(.spades), vulnerability: .eastWest)?.recommended.title
    case "7.4", "7.7":
        return CompetitiveAdvice(hand: hand, auction: .direct(.hearts), vulnerability: .both)?.recommended.title
    case "7.5", "7.9":
        return CompetitiveAdvice(hand: hand, auction: .direct(.clubs), vulnerability: .eastWest)?.recommended.title
    case "7.6":
        return CompetitiveAdvice(hand: hand, auction: .direct(.diamonds), vulnerability: .eastWest)?.recommended.title
    case "8.1", "8.5", "8.9":
        return TakeoutAdvice(hand: hand, auction: .direct(.clubs), vulnerability: .neither)?.recommended.courseLabel
    case "8.2", "8.7":
        return TakeoutAdvice(hand: hand, auction: .direct(.spades), vulnerability: .neither)?.recommended.courseLabel
    case "8.3", "8.8":
        return TakeoutAdvice(hand: hand, auction: .direct(.diamonds), vulnerability: .neither)?.recommended.courseLabel
    case "8.4", "8.6", "8.10":
        return TakeoutAdvice(hand: hand, auction: .direct(.hearts), vulnerability: .neither)?.recommended.courseLabel
    case "9.1", "9.10":
        return TakeoutAdvice(hand: hand, auction: .afterPartnerDouble(.clubs), vulnerability: .neither)?.recommended.courseLabel
    case "9.2", "9.5", "9.9":
        return TakeoutAdvice(hand: hand, auction: .afterPartnerDouble(.spades), vulnerability: .neither)?.recommended.courseLabel
    case "9.3", "9.7":
        return TakeoutAdvice(hand: hand, auction: .afterPartnerDouble(.diamonds), vulnerability: .neither)?.recommended.courseLabel
    case "9.4", "9.6", "9.8":
        return TakeoutAdvice(hand: hand, auction: .afterPartnerDouble(.hearts), vulnerability: .neither)?.recommended.courseLabel
    default: return nil
    }
}

private extension TakeoutCall {
    // The course spells out Double and uses bidding-box labels for other calls.
    var courseLabel: String {
        switch self {
        case .double: spoken
        case .bid(let bid): bid.title
        }
    }
}

@Test func courseTakeoutLabels() {
    #expect(TakeoutCall.double.courseLabel == "Double")
    #expect(TakeoutCall.pass.courseLabel == "Pass")
    #expect(TakeoutCall.bid(.suit(1, .spades)).courseLabel == "1♠")
    #expect(TakeoutCall.bid(.noTrump(1)).courseLabel == "1NT")
}

// Regression baseline from the hand review, including the PR21/22 alternatives.
// Keep these literal expectations separate from the course and advice engines.
// A deliberate change to a teaching agreement needs a fresh review here.
@Test func reviewedCourseAnswersAndAlternatives() throws {
    let keys = [
        "8|12|14|10|16|11|20|9|6|13",
        "4–4–3–2|5–4–2–2|5–3–3–2|4–4–4–1|4–3–3–3|20|20|19|19|21",
        "1NT|1NT|1♠|1♥|Pass|1♣|2NT|2♣|2♥|2♦",
        "Pass|2NT|3NT|2♣|2♣|2♠|2♥|2♦|3♥|4♠",
        "2♥|3♠|4♥|1♠|1♥|2♥|1NT|Pass|2♣|2♣",
        "1NT|2NT|3NT|2♥|2♠|2♦|Pass|3NT|Pass|4♥",
        "1♠|1♥|Pass|2♣|Pass|2♠|Pass|3♥|1NT|1NT",
        "Double|Double|Double|Pass|Pass|1♠|1NT|Double|Double|Double",
        "1♠|2♣|1♥|2♠|3♥|3♣|1NT|2NT|3NT|2♣",
        "South|West|9|No|East|Yes|No|1♠|North|12",
        "Q♠|6♥|K♦|6♦|8♥|5♠|J♣|A♥|7♦|4♦",
        "0|K♠|Q♠|5|Dummy’s trumps|Diamonds|Dummy|2|1|A♣",
        "2NT|4♥|3♠|3NT|3♥|4♠|2NT|3NT|3♥|3NT",
        "Double|1♠|Double|2♥|Double|Double|1♠|2♥|Double|Double",
        "2♥|3NT|3♣|3NT|3NT|2♥|3♣|3NT|2♥|3♣",
        "5♣|5♦|5♥|5♠|Pass|6NT|6♠|6♦|6♣|6♥"
    ]
    let extras = ["3.3": "1NT", "7.3": "2♥", "7.4": "Pass", "7.7": "1♠",
                  "8.2": "Pass", "9.4": "1NT"]
    try #require(CourseUnit.all.count == keys.count)
    for (unit, row) in zip(CourseUnit.all, keys) {
        let answers = row.split(separator: "|").map(String.init)
        try #require(unit.exercises.count == answers.count)
        for (item, expected) in zip(unit.exercises, answers) {
            #expect(item.answer == expected, "Preferred call for \(item.id)")
            var allowed = Set([expected])
            if let extra = extras[item.id] { allowed.insert(extra) }
            let accepted = Set(item.choices.filter { item.accepts($0) })
            #expect(accepted == allowed, "Credit for \(item.id)")
        }
    }
}

// Fresh holdings with explicit expected calls. No course key or generator is
// used to supply the input, auction context or expected recommendation.
@Test func independentAcolDecisions() throws {
    let balanced = try holding("Q83 A742 K63 K92")
    #expect(OpeningAdvice(balanced)?.recommended == .oneNT)
    let invitation = try holding("K82 QJ75 T84 AJ4")
    #expect(ResponseAdvice(opening: .oneNT, hand: invitation)?.recommended == .suit(2, .clubs))
    let opener = try holding("K83 AQ74 K62 AJ2")
    #expect(RebidAdvice(hand: opener, response: .suit(2, .clubs))?.recommended == .noTrump(3))
    let overcaller = try holding("AKJ84 63 J72 853")
    let overcall = CompetitiveAdvice(hand: overcaller, auction: .direct(.hearts), vulnerability: .both)
    #expect(overcall?.recommended == .suit(1, .spades))
    let shortClub = try holding("AJ84 K763 Q852 A")
    let direct = TakeoutAdvice(hand: shortClub, auction: .direct(.clubs), vulnerability: .neither)
    #expect(direct?.recommended == .double)
    let responder = try holding("KJ84 63 A72 J853")
    let reply = TakeoutAdvice(hand: responder, auction: .afterPartnerDouble(.hearts), vulnerability: .both)
    #expect(reply?.recommended == .bid(.suit(2, .spades)))
    let stopped = try holding("842 A63 Q752 853")
    let nt = TakeoutAdvice(hand: stopped, auction: .afterPartnerDouble(.hearts), vulnerability: .neither)
    #expect(nt?.recommended == .bid(.noTrump(1)))
}
