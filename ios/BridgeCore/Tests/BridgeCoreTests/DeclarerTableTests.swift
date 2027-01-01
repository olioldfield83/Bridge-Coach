import BridgeCore
import Testing

@Test func playThirteenTricksAndReplay() throws {
    for game in PracticeGame.allCases {
        for risk in Vulnerability.allCases {
            let deal = Deal.random(dealer: .south)
            var table = DeclarerTable(deal: deal, game: game, vulnerability: risk)
            let lead = table.current
            #expect(lead.first?.seat == .west)
            #expect(table.turn == .north)
            #expect(table.dummy.count == 13)
            #expect(table.score == nil)
            let wrong = try #require(table.south.first)
            table.choose(wrong)
            #expect(table.current == lead)
            for trick in 1...13 {
                for _ in 0..<2 {
                    #expect(table.turn == .north || table.turn == .south)
                    let card = try #require(table.legal.first)
                    table.choose(card)
                }
                #expect(table.taken + table.lost == trick)
                #expect(table.current.count == 4)
                #expect(table.paused == (trick < 13))
                #expect(table.legal.isEmpty)
                table.nextTrick()
            }
            let score = try #require(table.score)
            var replay = BoardPlay(deal: deal, declarer: .south, trump: game.trump)
            for trick in table.history {
                for action in trick.plays { try replay.play(action.card, from: action.seat) }
            }
            let expected = try replay.score(level: game.level, vulnerability: risk, doubling: .undoubled)
            #expect(score == expected)
            #expect(replay.isComplete)
            let original = table.history
            table.restart()
            #expect(table.current == lead)
            #expect(table.history.isEmpty)
            #expect(table.score == nil)
            for trick in original {
                for action in trick.plays where action.seat == .north || action.seat == .south {
                    try #require(table.legal.contains(action.card))
                    table.choose(action.card)
                }
                #expect(table.history.last == trick)
                table.nextTrick()
            }
            #expect(table.history == original)
            #expect(table.score == score)
        }
    }
}
