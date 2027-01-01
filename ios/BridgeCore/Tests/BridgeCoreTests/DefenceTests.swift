@testable import BridgeCore
import Testing

private func spade(_ rank: Rank) -> Card { Card(.spades, rank) }
private func played(_ seat: Seat, _ rank: Rank) -> Play { Play(seat: seat, card: spade(rank)) }

@Test func leadUsesContractAndOnlyWestsHand() throws {
    let west = try holding("KQJ7 85 A642 963")
    #expect(Defence.opening(hand: west, game: .noTrump) == spade(.king))
    let short = try holding("7 852 KQ642 9632")
    #expect(Defence.opening(hand: short, game: .hearts) == spade(.seven))
    let controls = try holding("7 852 AK642 9632")
    #expect(Defence.opening(hand: controls, game: .hearts) == Card(.diamonds, .ace))
    let fourth = try holding("K9753 852 A64 96")
    #expect(Defence.opening(hand: fourth, game: .noTrump) == spade(.five))
}

@Test func secondHandWaitsOrCoversAnIsolatedHonour() {
    func defend(_ lead: Rank, _ remaining: [Rank]) -> Card? {
        Defence(seat: .east, legal: [spade(.king), spade(.two)], dummy: remaining.map(spade),
                trump: nil, trick: [played(.north, lead)], past: []).choose()
    }
    #expect(defend(.seven, [.jack]) == spade(.two))
    #expect(defend(.queen, [.four]) == spade(.king))
    #expect(defend(.queen, [.jack]) == spade(.two))
}

@Test func thirdHandPlaysLowestEqualAndRespectsPartner() {
    func defend(_ lead: Rank, _ legal: [Rank], past: [[Play]] = []) -> Card? {
        Defence(seat: .east, legal: legal.map(spade), dummy: [], trump: nil,
                trick: [played(.west, lead), played(.north, .three)], past: past).choose()
    }
    #expect(defend(.two, [.ace, .nine, .five]) == spade(.ace))
    #expect(defend(.two, [.king, .queen, .five]) == spade(.queen))
    #expect(defend(.king, [.ace, .five]) == spade(.five))
    #expect(defend(.ace, [.king, .queen, .five]) == spade(.five))
    let first = [played(.south, .queen), played(.west, .ace), played(.north, .six), played(.east, .four)]
    #expect(defend(.two, [.king, .jack, .five], past: [first]) == spade(.jack))
}

@Test func thirdHandCanSeeWhatDummyCanBeat() {
    func defend(_ threat: Rank) -> Card? {
        Defence(seat: .west, legal: [spade(.ace), spade(.ten), spade(.two)], dummy: [spade(threat)],
                trump: nil, trick: [played(.east, .seven), played(.south, .four)], past: []).choose()
    }
    #expect(defend(.five) == spade(.two))
    #expect(defend(.nine) == spade(.ten))
    #expect(defend(.queen) == spade(.ace))
}

@Test func fourthHandWinsEconomicallyAndNeverRuffsPartnersWinner() {
    let trick = [played(.north, .eight), played(.east, .king), played(.south, .three)]
    let trumps = [Card(.hearts, .nine), Card(.hearts, .two)]
    let discard = Card(.clubs, .five)
    let behind = Defence(seat: .west, legal: trumps + [discard], dummy: [], trump: .hearts, trick: trick, past: [])
    #expect(behind.choose() == discard)
    let losing = [played(.north, .eight), played(.east, .six), played(.south, .three)]
    let ruff = Defence(seat: .west, legal: trumps + [discard], dummy: [], trump: .hearts, trick: losing, past: [])
    #expect(ruff.choose() == Card(.hearts, .two))
    let over = [played(.north, .eight), played(.east, .six), Play(seat: .south, card: Card(.hearts, .five))]
    let overruff = Defence(seat: .west, legal: trumps + [discard], dummy: [], trump: .hearts, trick: over, past: [])
    #expect(overruff.choose() == Card(.hearts, .nine))
    let follow = Defence(seat: .west, legal: [spade(.king), spade(.nine)], dummy: [], trump: nil, trick: losing, past: [])
    #expect(follow.choose() == spade(.nine))
}

@Test func discardsProtectGuardedHonours() {
    let club = Card(.clubs, .six)
    let hand = [club, Card(.diamonds, .king), Card(.diamonds, .two), Card(.hearts, .three)]
    let policy = Defence(seat: .east, legal: hand, dummy: [], trump: .hearts,
                         trick: [played(.west, .ace), played(.north, .five)], past: [])
    #expect(policy.choose() == club)
}

@Test func returnUsesPublicVoidsAndAvoidsGivingDummyARuff() {
    let history = [[played(.north, .seven), Play(seat: .east, card: Card(.clubs, .two)),
                    played(.south, .four), played(.west, .ace)]]
    let club = Card(.clubs, .ace)
    func lead(_ dummy: [Card]) -> Card? {
        Defence(seat: .west, legal: [club, spade(.two)], dummy: dummy, trump: .hearts,
                trick: [], past: history).choose()
    }
    #expect(lead([spade(.ten), Card(.hearts, .two), Card(.clubs, .six)]) == spade(.two))
    #expect(lead([Card(.hearts, .two), Card(.clubs, .six)]) == club)
}

@Test func returnRecognisesPromotedWinnersAndPartnersSuit() {
    let first = [played(.west, .two), played(.north, .five), played(.east, .ace), played(.south, .seven)]
    let club = Card(.clubs, .six)
    let policy = Defence(seat: .east, legal: [club, spade(.nine), spade(.four)], dummy: [],
                         trump: nil, trick: [], past: [first])
    #expect(policy.choose() == spade(.nine))
    let promoted = Defence(seat: .east, legal: [club, spade(.king), spade(.four), spade(.nine)], dummy: [],
                           trump: nil, trick: [], past: [first])
    #expect(promoted.choose() == spade(.king))
}
