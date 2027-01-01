@testable import BridgeCore
import Testing

@Test func techniqueExercisesAreCompleteAndDistinct() {
    let drills = PlayTechnique.allCases.flatMap { $0.drills }
    #expect(drills.count == 9)
    #expect(Set(drills.map(\.question)).count == 9)
    let valid = Set(Rank.allCases.map { $0 == .ten ? "10" : $0.symbol })
    for drill in drills {
        let ranks = (drill.north + " " + drill.south).split(separator: " ").map(String.init)
        #expect(Set(ranks).count == ranks.count)
        #expect(Set(ranks).isSubset(of: valid))
        #expect(drill.choices.count >= 2)
        #expect(Set(drill.choices).count == drill.choices.count)
        #expect(drill.choices.contains(drill.answer))
        #expect(!drill.explanation.isEmpty)
    }
}

private func ideas(_ n: [Rank], _ s: [Rank], game: PracticeGame = .noTrump,
                   lead: Suit = .clubs) -> [TechniqueCue] {
    DeclarerPlan(dummy: n.map { Card(.spades, $0) }, south: s.map { Card(.spades, $0) },
                 game: game).cues(excluding: lead)
}

@Test func finesseDirectionDependsOnWhoHoldsTheQueen() throws {
    let north = try #require(ideas([.ace, .queen], [.two]).first { $0.technique == .finesse })
    #expect(north.destination == .north)
    #expect(north.message.contains("West"))
    let south = try #require(ideas([.two], [.ace, .queen]).first { $0.technique == .finesse })
    #expect(south.destination == .south)
    #expect(south.message.contains("East"))
    #expect(!ideas([.ace, .queen], [.king, .two]).contains { $0.technique == .finesse })
    #expect(!ideas([.ace], [.queen, .two]).contains { $0.technique == .finesse })
}

@Test func entryNeedsAnApproachAndNeverUsesOpeningSuit() {
    #expect(ideas([.ace], []).isEmpty)
    #expect(ideas([.ace, .queen], [.two], lead: .spades).isEmpty)
    #expect(ideas([.two], [.ace]).first?.destination == .south)
    #expect(ideas([.ace], [.two]).first?.technique == .entry)
}

@Test func sequenceNeedsAMissingAceAndLengthUsesVisibleSplit() throws {
    let run: [Rank] = [.king, .queen, .jack]
    #expect(ideas(run, [.three]).first?.technique == .establish)
    #expect(!ideas(run, [.ace]).contains { $0.technique == .establish })
    #expect(!ideas(run, [.three], game: .spades).contains { $0.technique == .establish })
    let long: [Rank] = [.ace, .king, .seven, .six, .five]
    let idea = try #require(ideas([.four, .three, .two], long).first { $0.technique == .establish })
    #expect(idea.destination == .south)
    #expect(idea.message.contains("3–2"))
}

@Test func oneCuePerTechniqueAndNoDependencyOnCardOrder() throws {
    let n = try holding("AQ6 AQ5 KQJ4 732")
    let s = try holding("842 632 765 A985")
    let plan = DeclarerPlan(dummy: n.cards, south: s.cards, game: .noTrump)
    let cues = plan.cues(excluding: .clubs)
    #expect(Set(cues.map(\.technique)) == Set(PlayTechnique.allCases))
    #expect(cues.count == 3)
    let reversed = DeclarerPlan(dummy: Array(n.cards.reversed()), south: Array(s.cards.reversed()), game: .noTrump)
    #expect(cues == reversed.cues(excluding: .clubs))
}

@Test func preferAnOutsideEntryToTheLongHand() throws {
    let n = try holding("AK754 A3 854 742")
    let s = try holding("632 K54 A32 AJ63")
    let cues = DeclarerPlan(dummy: n.cards, south: s.cards, game: .noTrump).cues(excluding: .clubs)
    let entry = try #require(cues.first { $0.technique == .entry })
    #expect(entry.suit == .hearts)
    #expect(entry.destination == .north)
}
