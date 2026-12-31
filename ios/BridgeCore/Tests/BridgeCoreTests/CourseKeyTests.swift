import BridgeCore
import Testing

// Reference the same bidding contexts as the published questions. Check each
// fixed answer independently against the engines used by the random trainers.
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
