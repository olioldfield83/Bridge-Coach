import BridgeCore
import Testing

@Test func referenceCoversEveryCourseGuideOnce() {
    let topics = AcolReference.topics
    #expect(topics.map(\.id) == CourseUnit.all.map(\.id))
    #expect(Set(topics.map(\.id)).count == topics.count)
    #expect(topics.map(\.guide) == CourseUnit.all.map(\.guide))
    for topic in topics {
        #expect(!topic.notes.isEmpty)
        #expect(topic.notes.allSatisfy { !$0.heading.isEmpty && !$0.text.isEmpty })
    }
}

@Test func referenceSearchMatchesBidsAndCommonSpellings() {
    func ids(_ query: String) -> [Int] { AcolReference.search(query).map(\.id) }
    #expect(ids("  ") == CourseUnit.all.map(\.id))
    #expect(ids(" 2nt  REBIDS ").contains(6))
    #expect(ids("no-trump") == ids("NT"))
    #expect(ids("no trumps").contains(6))
    #expect(ids("take-out doubles").contains(8))
    #expect(ids("take out double").contains(9))
    #expect(ids("cue bid").contains(9))
    #expect(ids("negative double") == [14])
    #expect(ids("RKCB 1430") == [16])
    #expect(ids("xyzzy").isEmpty)
}

@Test func referenceShowsBothJumpContexts() throws {
    let rebid = try #require(AcolReference.topics.first { $0.id == 6 })
    let examples = rebid.notes.map(\.heading)
    #expect(examples.contains("1♦ – 1♥ – ?"))
    #expect(examples.contains("1♠ – 2♣ – ?"))
    #expect(examples.contains("1♦ – 1NT – ?"))
    let reply = try #require(AcolReference.topics.first { $0.id == 9 })
    #expect(reply.notes.contains { $0.text.contains("1♠ and 2♦") && $0.text.contains("2♠ or 3♦") })
}
