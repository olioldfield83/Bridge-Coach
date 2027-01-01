import BridgeCore
import Foundation
import Testing

private func withProgressDefaults(_ test: (UserDefaults) throws -> Void) throws {
    let suite = "bridgeCoach.tests." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    try test(defaults)
}

private func record(_ area: PracticeArea, successes: Int, hands: Int, in progress: inout LearningProgress) {
    for index in 0..<hands {
        var hand = HandAttempt()
        if let result = hand.finish(area, success: index < successes) { progress.add(result) }
    }
}

@Test func courseAndStartersSurviveRelaunchAndCorrection() throws {
    try withProgressDefaults { defaults in
        var progress = LearningProgress.load(from: defaults)
        let questions = CourseUnit.all.flatMap { $0.exercises }
        let item = try #require(questions.first { $0.id == "9.4" })
        let first = try #require(Lesson.samples.first)
        var attempt = Attempt(first)
        attempt.select(0)
        progress.session.record(attempt)
        progress.course.record("1♠", for: item)
        record(.opening, successes: 1, hands: 2, in: &progress)
        progress.save(to: defaults)
        var restored = LearningProgress.load(from: defaults)
        #expect(restored.course.missed.map(\.id) == ["9.4"])
        #expect(restored.session.answered.contains(first.topic))
        restored.course.record("1NT", for: item)
        restored.save(to: defaults)
        let corrected = LearningProgress.load(from: defaults)
        #expect(corrected.course.responses.count == 1)
        #expect(corrected.course.missed.isEmpty)
        #expect(corrected.stats(.opening).rate == 0.5)
        #expect(corrected.hands == 2)
    }
}

@Test func firstAttemptAndCompletedAuctionCountOnce() throws {
    var lead = HandAttempt()
    let wrong = lead.finish(.lead, success: false)
    let retry = lead.finish(.lead, success: true)
    #expect(wrong?.success == false)
    #expect(retry == nil)
    var auction = HandAttempt()
    let skipped = auction.finishAuction()
    #expect(skipped == nil)
    auction.noteCall(at: 0, accepted: false)
    auction.noteCall(at: 0, accepted: true)
    auction.noteCall(at: 4, accepted: true)
    let result = auction.finishAuction()
    #expect(result?.area == .auction)
    #expect(result?.success == false)
    let replay = auction.finishAuction()
    #expect(replay == nil)
}

@Test func boundedHistoryKeepsLifetimeTotalsAndContractResults() throws {
    try withProgressDefaults { defaults in
        var data = LearningProgress()
        record(.lead, successes: 18, hands: 25, in: &data)
        for success in [true, false] {
            var hand = HandAttempt()
            let first = hand.finish(.declarer, success: success, contract: "4♥")
            data.add(try #require(first))
            let replay = hand.finish(.declarer, success: true, contract: "4♥")
            #expect(replay == nil)
        }
        data.save(to: defaults)
        let restored = LearningProgress.load(from: defaults)
        #expect(restored.recent.count == 20)
        #expect(restored.recent.first?.contract == "4♥")
        #expect(restored.recent.first?.success == false)
        #expect(restored.stats(.declarer).successes == 1)
        #expect(restored.stats(.declarer).hands == 2)
        #expect(restored.stats(.lead).successes == 18)
        #expect(restored.hands == 27)
    }
}

@Test func compareOnlyEstablishedTopicsAndPreserveTies() {
    var data = LearningProgress()
    #expect(data.stats(.opening).rate == nil)
    record(.opening, successes: 4, hands: 5, in: &data)
    record(.takeout, successes: 4, hands: 5, in: &data)
    record(.lead, successes: 1, hands: 4, in: &data)
    record(.declarer, successes: 0, hands: 10, in: &data)
    record(.auction, successes: 9, hands: 10, in: &data)
    #expect(data.comparison?.strongest == nil)
    record(.lead, successes: 0, hands: 1, in: &data)
    #expect(data.comparison?.strongest == [.opening, .takeout])
    #expect(data.comparison?.practise == [.lead])
}

@Test func corruptDataAndResetLeaveAppearanceAlone() throws {
    try withProgressDefaults { defaults in
        defaults.set("Dark", forKey: "appearance")
        defaults.set(Data("broken".utf8), forKey: "bridgeCoach.learning.v1")
        var data = LearningProgress.load(from: defaults)
        #expect(data.hands == 0)
        record(.rebid, successes: 1, hands: 1, in: &data)
        data.save(to: defaults)
        #expect(LearningProgress.load(from: defaults).hands == 1)
        LearningProgress().save(to: defaults)
        #expect(defaults.object(forKey: "bridgeCoach.learning.v1") == nil)
        #expect(defaults.string(forKey: "appearance") == "Dark")
    }
}
