import BridgeCore
import Testing

private func outcome(_ area: PracticeArea, _ correct: Bool) throws -> PracticeResult {
    var attempt = HandAttempt()
    let result = attempt.finish(area, success: correct)
    return try #require(result)
}

private func sample(_ area: PracticeArea, _ successes: Int, _ hands: Int, in data: inout LearningProgress) throws {
    for i in 0..<hands {
        data.add(try outcome(area, i < successes))
    }
}

@Test func newAndTiedLearnersGetOneOfEachTrainer() throws {
    var data = LearningProgress()
    let first = PracticePlan(progress: data)
    #expect(first.basis == .mixed)
    #expect(first.hands == [.opening, .response, .rebid, .competition, .takeout, .lead])
    try sample(.opening, 4, 5, in: &data)
    try sample(.takeout, 0, 4, in: &data)
    try sample(.auction, 0, 10, in: &data)
    try sample(.declarer, 1, 10, in: &data)
    #expect(PracticePlan(progress: data).basis == .mixed)
    try sample(.lead, 8, 10, in: &data)
    let tied = PracticePlan(progress: data)
    #expect(tied.basis == .mixed)
    #expect(Set(tied.hands) == Set(first.hands))
}

@Test func missedQuestionsGuidePracticeUntilCorrected() throws {
    let questions = CourseUnit.all.flatMap { $0.exercises }
    let direct = try #require(questions.first { $0.id == "8.2" })
    let response = try #require(questions.first { $0.id == "9.4" })
    var data = LearningProgress()
    data.course.record("1NT", for: direct)
    data.course.record("1♠", for: response)
    let plan = PracticePlan(progress: data)
    #expect(plan.basis == .missedLessons)
    #expect(plan.focus == [.takeout])
    #expect(plan.hands.filter { $0 == .takeout }.count == 4)
    data.course.record("Pass", for: direct)
    data.course.record("1NT", for: response)
    #expect(PracticePlan(progress: data).basis == .mixed)
}

@Test func weakerTopicsShareHandsWithLessPractisedAreas() throws {
    var data = LearningProgress()
    try sample(.takeout, 1, 5, in: &data)
    try sample(.opening, 4, 5, in: &data)
    try sample(.lead, 0, 4, in: &data)
    let plan = PracticePlan(progress: data)
    #expect(plan.basis == .accuracy)
    #expect(plan.focus == [.takeout])
    #expect(plan.hands == [.takeout, .takeout, .response, .takeout, .takeout, .rebid])
    try sample(.lead, 1, 1, in: &data)
    let tied = PracticePlan(progress: data)
    #expect(tied.focus == [.takeout, .lead])
    #expect(tied.hands.filter { $0 == .takeout }.count == 2)
    #expect(tied.hands.filter { $0 == .lead }.count == 2)
}

@Test func fiveJointWeakestTopicsAllReceivePractice() throws {
    var data = LearningProgress()
    for area in PracticePlan.topics where area != .advanced {
        try sample(area, area == .opening ? 5 : 2, 5, in: &data)
    }
    let plan = PracticePlan(progress: data)
    #expect(plan.focus.count == 5)
    #expect(plan.hands.count == 6)
    #expect(Set(plan.hands) == Set(PracticePlan.topics.filter { $0 != .advanced }))
}

@Test func oneResultPerHandWithStablePlanAndFreshNextSession() throws {
    var data = LearningProgress()
    try sample(.lead, 2, 5, in: &data)
    try sample(.opening, 3, 5, in: &data)
    var session = PersonalisedSession(plan: PracticePlan(progress: data))
    session.advance(from: 0)
    #expect(session.index == 0)
    session.record(try outcome(.opening, true), at: 0)
    #expect(session.results.isEmpty)
    for index in 0..<6 {
        let area = try #require(session.current)
        let result = try outcome(area, true)
        if session.record(result, at: index) { data.add(result) }
        let duplicate = session.record(try outcome(area, false), at: index)
        #expect(!duplicate)
        session.advance(from: index)
        session.advance(from: index)
        let stale = session.record(result, at: index)
        #expect(!stale)
    }
    #expect(session.current == nil)
    #expect(session.correct == 6)
    #expect(data.hands == 16)
    #expect(session.plan.focus == [.lead])
    #expect(PracticePlan(progress: data).focus == [.opening])
}
