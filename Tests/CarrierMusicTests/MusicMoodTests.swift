import CarrierCore
import CarrierGen
import CarrierMusic
import TestSupport
import Testing

@Suite struct MusicMoodTests {
    static func moods() throws -> MusicMoodThresholds {
        try #require(try BundledContent.load().music).moods
    }

    @Test func aFreshBreachIsCalm() throws {
        let content = try #require(try BundledContent.load().breach)
        let engine = BreachEngine(content: content)
        let (state, _) = engine.start(seed: 1993, roleID: "corporate", owned: 1)
        let mood = MusicMood.breach(state, engine: engine, moods: try Self.moods())
        #expect(mood == MusicMood(stress: 0, depth: 0, imminent: false, scene: .playing))
    }

    @Test func theBreachsAlarmAndDepthDriveTheMood() throws {
        let content = try #require(try BundledContent.load().breach)
        let engine = BreachEngine(content: content)
        var (state, _) = engine.start(seed: 1993, roleID: "corporate", owned: 1)
        var cues: [MusicCue] = []
        // Play the first playable card each step, ending turns, until over.
        for _ in 0..<60 where !state.isOver {
            let playable = state.hand.indices.first {
                engine.apply(.play(handIndex: $0), to: state).1.allSatisfy {
                    if case .rejected = $0 { false } else { true }
                }
            }
            let (next, events) = engine.apply(playable.map { .play(handIndex: $0) } ?? .endTurn, to: state)
            state = next
            cues += MusicCue.breach(events, content: content)
        }
        let mood = MusicMood.breach(state, engine: engine, moods: try Self.moods())
        #expect(mood.stress == min(100, state.alarm * 100 / content.alarm.max))
        #expect(mood.scene != .playing)
        #expect(cues.contains(.blip))
        #expect([MusicCue.resolve, .collapse, .jackOut].contains(cues.last))
    }

    /// Only a move that would hurt now brings in the riser: taking access
    /// the player does not hold yet is no threat.
    @Test func onlyAMoveThatHurtsIsABlowToCome() throws {
        let content = try #require(try BundledContent.load().breach)
        let engine = BreachEngine(content: content)
        let (state, _) = engine.start(seed: 1993, roleID: "corporate", owned: 1)
        let max = content.alarm.max
        let closes = try #require(content.sysop.intents.first { !($0.removes ?? []).isEmpty })
        #expect(!MusicMood.threatens(closes, state, max: max, blowFrom: try Self.moods().blowFromPercent))
        var loud = closes
        loud.removes = nil
        loud.alarm = max
        #expect(MusicMood.threatens(loud, state, max: max, blowFrom: try Self.moods().blowFromPercent))
    }

    @Test func breachCuesFollowTheEvents() throws {
        let content = try #require(try BundledContent.load().breach)
        let watch = try #require(content.sysop.intents.first { !(($0.alarm ?? 0) >= 10) && $0.removes == nil })
        let events: [BreachEvent] = [
            .chipped(by: "BRUTE FORCE", amount: 3, left: nil), .passwordCracked, .reachedDepth(2, prize: "X"),
            .sysopActs(watch.label, removed: [], alarm: 4),
            .sysopActs("CLOSES A PORT", removed: ["foothold"], alarm: 9),
            .fizzled(card: "DICTIONARY", because: "STRONG", alarm: 10), .ended(.traced, prize: nil),
        ]
        #expect(
            MusicCue.breach(events, content: content) == [
                .blip, .crack, .depth, .knock, .strike, .glitch, .collapse,
            ])
    }

    @Test func aCrackNearTheEndIsImminent() throws {
        let content = try #require(try BundledContent.load().crack)
        let engine = CrackRunEngine(content: content)
        var (state, _) = engine.start(seed: 1994)
        #expect(MusicMood.crack(state, content: content).imminent == false)
        for _ in 0..<40 where !state.isOver && !MusicMood.crack(state, content: content).imminent {
            state = engine.apply(.crack(.hold), to: state).0
        }
        let mood = MusicMood.crack(state, content: content)
        #expect(mood.imminent || mood.scene == .lost)
        #expect(
            MusicCue.crack([.crack(.placed(symbol: "A", slot: 0, replaced: nil)), .won(servers: 3)]) == [
                .tick, .resolve,
            ])
    }

    @Test func aContractStartsQuietAndReachesTheFight() throws {
        let content = try BundledContent.load()
        let objective = try #require(content.defaultObjective)
        let engine = ContractEngine(content: content)
        let network = try NetworkGenerator(content: content).generate(seed: 1994)
        var (state, _) = engine.start(seed: 1994, network: network, objective: objective)
        let mapMood = MusicMood.contract(state, moods: try Self.moods())
        #expect(mapMood.scene == .playing)
        #expect(mapMood.depth <= 1)
        let target = try #require(state.network.attackable.first)
        let (next, events) = engine.apply(.attack(node: target), to: state)
        state = next
        let fightMood = MusicMood.contract(state, moods: try Self.moods())
        #expect(fightMood.depth == 1)
        #expect(fightMood.scene == .playing)
        #expect(mapMood.context == .map)
        let role = try #require(state.fight).machine.role
        #expect(fightMood.context == (role == .neutral ? .fight : .sysop))
        _ = MusicCue.contract(events)
    }

    /// A fight against a sysop's machine or the root is the boss: it plays
    /// the sysop's style, and a neutral machine the fight's.
    @Test func aSysopsMachineIsTheBossContext() throws {
        let content = try BundledContent.load()
        let objective = try #require(content.defaultObjective)
        let engine = ContractEngine(content: content)
        let network = try NetworkGenerator(content: content).generate(seed: 1994)
        let (start, _) = engine.start(seed: 1994, network: network, objective: objective)
        let target = try #require(start.network.attackable.first)
        var state = engine.apply(.attack(node: target), to: start).0
        var fight = try #require(state.fight)
        for role in NodeRole.allCases {
            fight.machine.role = role
            state.phase = .fight(node: target, state: fight, deck: [])
            let context = MusicMood.contract(state, moods: try Self.moods()).context
            #expect(context == (role == .neutral ? .fight : .sysop), "\(role)")
        }
    }

    @Test func eachModeNamesItsContext() throws {
        let content = try #require(try BundledContent.load().crack)
        let (state, _) = CrackRunEngine(content: content).start(seed: 1994)
        #expect(MusicMood.crack(state, content: content).context == .crack)
    }

    @Test func aMoodStaysInItsRanges() {
        let mood = MusicMood(stress: 140, depth: 9)
        #expect(mood.stress == 100)
        #expect(mood.depth == 3)
        #expect(MusicMood(stress: -5, depth: -1) == MusicMood(stress: 0, depth: 0))
    }
}
