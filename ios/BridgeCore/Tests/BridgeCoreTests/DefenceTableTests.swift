@testable import BridgeCore
import Foundation
import Testing

@Test func westLeadsBlindAndEastSeesDummyAfterItsFirstPlay() throws {
    let deal = Deck().deal(dealer: .south)
    var west = DefenceTable(deal: deal, position: .west, game: .noTrump, vulnerability: .neither)
    #expect(west.dummy == nil)
    #expect(west.current.isEmpty)
    #expect(west.legal == deal[.west].cards)
    #expect(west.hint?.card == Defence.opening(hand: deal[.west], game: .noTrump))
    let wrong = try #require(deal[.north].cards.first)
    west.choose(wrong)
    #expect(west.notes.isEmpty)
    #expect(west.dummy == nil)
    let east = DefenceTable(deal: deal, position: .east, game: .noTrump, vulnerability: .neither)
    #expect(east.current.map(\.seat) == [Seat.west, .north])
    #expect(east.current.first?.card == west.hint?.card)
    #expect(east.dummy?.count == 12)
    #expect(east.hand == deal[.east].cards)
    #expect(east.target == 5)
    #expect(east.fourthSeatReview(at: -1) == nil)
}

@Test func defenceRejectsRevokesAndExtraPlaysDuringPause() throws {
    let deal = Deck().deal(dealer: .south)
    var table = DefenceTable(deal: deal, position: .east, game: .hearts, vulnerability: .both)
    #expect(table.target == 4)
    let lead = try #require(table.current.first)
    let wrong = try #require(table.hand.first { $0.suit != lead.card.suit })
    let before = table.current
    table.choose(wrong)
    #expect(table.current == before)
    #expect(table.notes.isEmpty)
    let legal = try #require(table.legal.first)
    table.choose(legal)
    #expect(table.paused)
    let another = try #require(table.hand.first)
    table.choose(another)
    #expect(table.history.count == 1)
    #expect(table.notes.count == 1)
    #expect(table.hand.contains(another))
    #expect(table.hint == nil)
}

@Test func bothDefendersPlayLegalCompleteDealsAndReplayExactly() throws {
    for position in DefenceTable.Position.allCases {
        for game in PracticeGame.allCases {
            for deal in [Deck().deal(dealer: .south), Deal.random(dealer: .south)] {
                var table = DefenceTable(deal: deal, position: position, game: game, vulnerability: .both)
                var check = BoardPlay(deal: deal, declarer: .south, trump: game.trump)
                var choices: [Card] = []
                for index in 0..<13 {
                    let hint = try #require(table.hint)
                    #expect(table.legal.contains(hint.card))
                    #expect(!hint.reason.isEmpty)
                    let card = try #require(index.isMultiple(of: 2) ? table.legal.first : table.legal.last)
                    choices.append(card)
                    table.choose(card)
                    let trick = try #require(table.history.last)
                    #expect(table.notes.last == hint)
                    #expect(table.history.count == index + 1)
                    #expect(table.current == trick.plays)
                    #expect(table.paused == (index < 12))
                    #expect(table.legal.isEmpty)
                    for action in trick.plays { try check.play(action.card, from: action.seat) }
                    #expect(table.taken == check.defenderTricks)
                    if trick.plays.last?.seat != position.seat {
                        #expect(table.fourthSeatReview(at: index) == nil)
                    }
                    table.nextTrick()
                }
                let score = try check.score(level: game.level, vulnerability: .both)
                #expect(table.score == score)
                #expect((table.taken >= table.target) == (score.eastWest > 0))
                #expect(table.hand.isEmpty)
                let history = table.history
                let notes = table.notes
                table.restart()
                #expect(table.score == nil)
                #expect(table.notes.isEmpty)
                for card in choices {
                    table.choose(card)
                    table.nextTrick()
                }
                #expect(table.history == history)
                #expect(table.notes == notes)
                #expect(table.score == score)
            }
        }
    }
}

@Test func defenceProgressIsSeparateAndSurvivesRelaunch() throws {
    let name = "bridgeCoach.tests." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    var progress = LearningProgress()
    var tracker = HandAttempt()
    let first = tracker.finish(.defence, success: true, contract: "3NT")
    let result = try #require(first)
    progress.add(result)
    let replay = tracker.finish(.defence, success: false, contract: "3NT")
    #expect(replay == nil)
    progress.save(to: defaults)
    let restored = LearningProgress.load(from: defaults)
    #expect(restored.stats(.defence).successes == 1)
    #expect(restored.stats(.lead).hands == 0)
    #expect(restored.stats(.declarer).hands == 0)
    #expect(restored.recent.first?.area == .defence)
    #expect(!PracticePlan.topics.contains(.defence))
}

@Test func practiceDeclarerProtectsAWinnerButCoversAVulnerableLead() {
    let ace = Card(.clubs, .ace)
    let low = Card(.clubs, .three)
    func response(_ rank: Rank) -> Card? {
        DeclarerPolicy.choose(seat: .south, legal: [low, ace], opposite: [], trump: nil,
                              trick: [Play(seat: .north, card: Card(.clubs, rank)),
                                      Play(seat: .east, card: Card(.clubs, .two))], played: [])
    }
    #expect(response(.king) == low)
    #expect(response(.four) == ace)
}
