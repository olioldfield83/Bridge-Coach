import Foundation

/// The course owns the agreements. These notes can be read without starting a question.
public struct AcolReference: Identifiable, Sendable {
    public struct Note: Sendable {
        public let heading: String
        public let text: String

        init(_ heading: String, _ text: String) {
            self.heading = heading
            self.text = text
        }
    }

    public enum Group: String, CaseIterable, Sendable {
        case basics = "Getting started"
        case bidding = "Bidding and competition"
        case play = "Auctions and play"
        case advanced = "Advanced bidding"
    }

    public var group: Group {
        switch id {
        case ...3: .basics
        case 4...9: .bidding
        case 10...12: .play
        default: .advanced
        }
    }

    public let id: Int
    public let title: String
    public let guide: String
    public let notes: [Note]

    public static let topics = CourseUnit.all.map { unit in
        AcolReference(id: unit.id, title: unit.title, guide: unit.guide, notes: details[unit.id] ?? [])
    }

    private static func normalise(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "–", with: " ")
            .replacingOccurrences(of: "doubles", with: "double")
            .replacingOccurrences(of: "rebids", with: "rebid")
            .replacingOccurrences(of: "no trumps", with: "nt")
            .replacingOccurrences(of: "no trump", with: "nt")
            .replacingOccurrences(of: "take out", with: "takeout")
    }

    public static func search(_ query: String) -> [AcolReference] {
        let words = normalise(query).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !words.isEmpty else { return topics }
        return topics.filter { topic in
            let fields = [topic.title, topic.guide] + topic.notes.flatMap { [$0.heading, $0.text] }
            let index = normalise(fields.joined(separator: " "))
            return words.allSatisfy { word in
                if word == "nt" {
                    return index.split(whereSeparator: { !$0.isLetter }).contains("nt")
                }
                return index.contains(word)
            }
        }
    }

    private static let details: [Int: [Note]] = [
        1: [Note("A quick count", "♠A Q, ♥K and ♦J give 4 + 2 + 3 + 1 = 10 HCP. Count the honours before considering shape.")],
        2: [Note("Rule of 20", "With 11 HCP and suits of five and four cards, 11 + 5 + 4 reaches 20. Honours working together in those suits make opening more attractive.")],
        3: [
            Note("Four-card majors", "With opening strength outside our no-trump openings, usually start with the longest suit. With 4–4–3–2 and both majors, open hearts if opening a suit."),
            Note("Strong balanced hands", "Open 2NT on 20–22. With 23+ open 2♣. After partner’s waiting 2♦, rebid 2NT on 23–24 or 3NT on 25–27."),
            Note("Weak twos", "The drill looks for at least two of the ace, king and queen in a six-card suit, with no other four-card suit. Keep 2♣ for strong hands.")
        ],
        4: [
            Note("Natural weak takeout", "After 1NT, a weak hand with six hearts can bid 2♥ to play. Opener passes. With our agreements 2♦ would show diamonds."),
            Note("1NT – 2NT", "Partner invites game. Pass with 12 and bid 3NT with 14. With 13 the trainer prefers Pass but accepts 3NT too.")
        ],
        5: [Note("1♠ – 2♥", "Responder promises five hearts and at least 10 HCP. Opener can recognise an eight-card fit with just three hearts.")],
        6: [
            Note("1♦ – 1♥ – ?", "With no known major fit, 1NT is cheapest on 15–16. Jump to 2NT on 17–18 or to 3NT on 19."),
            Note("1♠ – 2♣ – ?", "Now 2NT is cheapest. It shows 15–16. Jump to 3NT with 17–19. The same 17 HCP that gave 2NT above now gives 3NT."),
            Note("1♦ – 1NT – ?", "Partner has limited their hand to 6–9. With a balanced hand, pass on 15, invite with 2NT on 16–18 and bid 3NT on 19."),
            Note("Reverse", "After 1♦ – 1♠, a rebid of 2♥ makes partner go to 3♦ to prefer diamonds. Our trainer asks for at least 16 points for this reverse.")
        ],
        7: [
            Note("Over their 1♥", "A natural 1♠ needs a sound five-card or longer suit. For a direct 1NT overcall, look for 16–18 balanced with a heart stopper."),
            Note("Weak jump overcalls", "We use 6–9 points with a good six-card suit at the two level or seven cards at the three level.")
        ],
        8: [
            Note("Normal takeout double", "Start with 12 HCP, at most two cards in their suit and at least three in every other suit. Over 1♥, a 4–1–4–4 hand can support any reply. A good five-card spade suit can make 1♠ preferable."),
            Note("Balancing doubles", "West opens 1♥ and both North and East pass. Your pass would end the auction. In this protective seat, you can allow roughly three points for partner. With four spades, a singleton heart and both minors four cards long, consider doubling from 9 HCP. At nine, vulnerable, we also accept Pass."),
            Note("Protective no trumps", "With a balanced hand, protective 1NT shows 11–14. Our examples have a stopper. With 15–18 and a stopper, double first and plan a minimum no-trump rebid. Compare the 16–18 direct 1NT overcall."),
            Note("A close double", "With 11 HCP, four cards in every unbid suit and a small singleton in their suit, the trainer accepts a light double when only the opponents are vulnerable. Pass is still the cautious choice."),
            Note("Doubler’s rebid", "After 1♣ – Double – Pass – 1♠ – Pass, partner may have nothing. Usually pass with 12–15. With 16–18 and four spades raise to 2♠. If partner had jumped to 2♠ instead, the same extra strength and fit justify 4♠."),
            Note("Rebid no trumps", "With 19–21 balanced, a stopper and no major fit, bid the cheapest no trump after partner’s forced suit reply. Over 1♠ bid 1NT. Over 2♦ bid 2NT. If partner instead bids 1NT on 6–9, your 19 already takes you to game."),
            Note("Double then bid", "With 19–21 balanced and a stopper, plan to double then show no trumps. Selected 17–21 hands with a powerful long suit can double then show that suit even without the usual support.")
        ],
        9: [
            Note("1♥ – Double – Pass – ?", "After partner’s takeout double, 1♠ and 2♦ are both minimum replies on 0–8. With 9–12 jump to 2♠ or 3♦ respectively. Count the jump from the cheapest legal bid in your suit."),
            Note("When to choose no trumps", "Prefer a clear major fit. Without an unbid four-card major, look for a balanced hand with protection in their suit, such as K–J–7. Partner is likely to be short there."),
            Note("Game strength", "With 13–15 and one clear five-card or longer major, bid game opposite a normal double. With only four cards, a cue bid can check for a fit. With a guard and no unbid four-card major, consider 3NT on a balanced hand."),
            Note("Forcing cue bid", "With 11+ and no clear choice, bid their suit. After 1♦ – Double – Pass, 2♦ asks partner to help find a fit. Neither player passes until a suit is agreed."),
            Note("Penalty conversion", "After 1♥ – Double – Pass, your pass leaves 1♥ doubled if West passes too. With ♥A K Q J 6 and a side ace, consider defending. Five small hearts offer much less defence. With those and four spades, bid 1♠ on a weak hand."),
            Note("After interference", "After 1♦ – Double – 1♠ the new bid cancels partner’s double. You can pass with little to offer. With five good hearts and 7 HCP, compete with 2♥. After 1NT a suit bid must start at the two level. After a redouble the original contract is still live. With a clear long suit and few values show partner a cheap escape."),
            Note("Responsive double", "After 1♣ – Double – 2♣, double again with both four-card majors and useful values. After 1♥ – Double – 2♥, our double shows both minors without four spades. These exercises use 8–10 HCP. The agreement applies after a raise, not a change of suit.")
        ],
        10: [Note("Counting tricks", "3NT needs nine tricks and 4♥ needs ten. In 1♥ – 3♥ – 4♥ with opponents passing, opener first named hearts and becomes declarer.")],
        11: [Note("Against a suit contract", "From A–K lead the ace. From K–Q lead the king. From two small cards lead the higher one if you choose that suit.")],
        12: [Note("Protect an entry", "If dummy has a long suit to establish, keep a way to reach it. Cashing a side ace too soon can leave winners stranded.")],
        13: [Note("1NT – 2♣ – 2♦", "Opener denies both four-card majors. With a balanced 12 HCP, invite with 2NT. With 14 HCP, bid 3NT.")],
        14: [Note("Who doubled?", "In 1♦ – 1♥ – Double, partner opened and you are responder. Your negative double shows four spades. Doubling an opponent’s opening directly is a takeout double.")],
        15: [Note("1♦ – 1♠ – 2♣ – 2♥", "Fourth suit forcing lets responder ask for more information. With game values and no heart stopper, find out whether opener can stop hearts before committing to 3NT.")],
        16: [
            Note("RKCB 1430", "With spades agreed, holding ♠K and ♥A as your only key cards, reply 5♥ without ♠Q or 5♠ with it. The trump king has already counted, so ignore it when answering 5NT."),
            Note("Quantitative 4NT", "After 1NT – 4NT, pass on a minimum 12 and accept with 6NT on 14. The trainer leaves the middle 13 to partnership judgement.")
        ]
    ]
}
