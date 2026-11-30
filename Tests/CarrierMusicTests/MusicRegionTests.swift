import CarrierMusic
import TestSupport
import Testing

@testable import CarrierCore

/// The music of the region breach (addendum 05): the contest's clock, the
/// regions held and the sysop's moves drive it.
@Suite struct MusicRegionTests {
    let content: BreachContent
    let contest: BreachContest
    let moods: MusicMoodThresholds

    init() throws {
        let pack = try BundledContent.load()
        content = try #require(pack.breach)
        contest = try #require(content.regions)
        moods = try #require(pack.music).moods
    }

    /// A fresh region breach on `role`, with nothing on the board.
    func start(_ role: String) -> (BreachEngine, BreachState) {
        let engine = BreachEngine(content: content)
        return (engine, engine.start(seed: 4, roleID: role, regions: true).0)
    }

    func mood(_ state: BreachState, _ engine: BreachEngine, contest: BreachContest? = nil) -> MusicMood {
        MusicMood.region(state, engine: engine, contest: contest ?? self.contest, moods: moods)
    }

    /// A kiosk is a fight; a corporate server or the root is the sysop's
    /// own fight, the boss.
    @Test(arguments: [("kiosk", MusicContext.fight), ("corporate", .sysop), ("root", .sysop)])
    func theServerPicksThePlace(role: String, context: MusicContext) {
        let (engine, state) = start(role)
        #expect(mood(state, engine).context == context)
    }

    /// Played from behind, the stress climbs every turn of the window, from
    /// under 30 to the top.
    @Test func theClockRaisesTheStress() {
        let (engine, opening) = start("kiosk")
        var state = opening
        let stresses = (1...contest.window).map { turn in
            state.turn = turn
            return mood(state, engine).stress
        }
        #expect(stresses.first ?? 100 < 30)
        #expect(stresses.last == 100)
        #expect(zip(stresses, stresses.dropFirst()).allSatisfy { $0 < $1 }, "\(stresses)")
    }

    /// The last turn is the blow to come while the player is short of the
    /// regions needed, and not once they hold enough.
    @Test func theLastTurnShortIsImminent() {
        let (engine, opening) = start("kiosk")
        var state = opening
        state.turn = contest.window
        #expect(mood(state, engine).imminent)
        var enough = contest
        enough.hold = 0
        #expect(!mood(state, engine, contest: enough).imminent)
        state.turn = contest.window - 1
        #expect(!mood(state, engine).imminent)
    }

    /// The alarm lifts the stress where the server counts it, and not on a
    /// kiosk, which has no alarm.
    @Test func theAlarmCountsOnlyWhereItIsOn() {
        let loud = content.alarm.max * 9 / 10
        let (corporateEngine, corporateOpening) = start("corporate")
        var corporate = corporateOpening
        corporate.turn = 1
        corporate.alarm = loud
        #expect(mood(corporate, corporateEngine).stress >= 90)
        let (kioskEngine, kioskOpening) = start("kiosk")
        var kiosk = kioskOpening
        kiosk.turn = 1
        kiosk.alarm = loud
        #expect(mood(kiosk, kioskEngine).stress < 30)
    }

    @Test(arguments: [(BreachOutcome.rooted, MusicScene.won), (.traced, .lost), (.jackedOut(depth: 1), .gone)])
    func eachEndingHasItsScene(outcome: BreachOutcome, scene: MusicScene) {
        let (engine, opening) = start("kiosk")
        var state = opening
        state.outcome = outcome
        #expect(mood(state, engine).scene == scene)
    }

    /// The contest has begun from the first turn: the arrangement is in.
    @Test func theContestStartsWithTheArrangementIn() {
        let (engine, state) = start("kiosk")
        #expect(mood(state, engine).depth >= 1)
    }

    @Test func regionEventsHaveCues() {
        let events: [BreachEvent] = [
            .programRun(uid: 1, card: "PORT KNOCK", region: "NETWORK", power: 2),
            .iceUp(uid: 2, card: "FIREWALL", region: "NETWORK", power: 3),
            .programDeleted(uid: 1, name: "PORT KNOCK", region: "NETWORK"),
            .iceDeleted(uid: 2, name: "FIREWALL", region: "NETWORK"),
            .ruleRevealed(region: "NETWORK", rule: "OPEN", text: "YOUR PROGRAMS HERE +1"),
            .ended(.rooted, prize: nil),
        ]
        #expect(MusicCue.region(events) == [.blip, .knock, .strike, .crack, .tick, .resolve])
    }
}
