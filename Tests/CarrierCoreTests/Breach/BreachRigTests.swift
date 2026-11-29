import CarrierCore
import TestSupport
import Testing

/// The two rig panels (addendum 04, §13): the player's rig explains its
/// numbers; the server's hardware shows as the player goes deeper.
@Suite struct BreachRigTests {
    let pack: ContentPack
    let content: BreachContent

    init() throws {
        pack = try BundledContent.load()
        content = try #require(pack.breach)
    }

    static let rig = BreachServerRig(
        org: "TEST TRUST", host: "gw.test.com", cpu: "68040/33", ramMB: 16, line: "9600 BAUD")

    func start(_ cards: [String], seed: UInt64 = 3) -> (BreachEngine, BreachState) {
        var rich = content
        rich.energy = 30
        rich.handSize = cards.count
        let engine = BreachEngine(content: rich)
        return (engine, engine.start(seed: seed, roleID: "corporate", deck: cards) { _ in Self.rig }.0)
    }

    func value(_ label: String, _ engine: BreachEngine, _ state: BreachState) -> String? {
        engine.serverPanel(state).first { $0.label == label }?.value
    }

    @Test func eachPartOfThePlayersRigShowsTheNumberItStandsFor() throws {
        let engine = BreachEngine(content: content)
        let specs = engine.rigSpecs()
        #expect(specs.count == content.rig.parts.count)
        #expect(specs.first { $0.label == "CPU" }?.effect == "\(content.energy) ENERGY")
        #expect(specs.first { $0.label == "CACHE" }?.effect == "HAND \(content.handSize)")
        #expect(content.rig.relicSlots == 2)
        #expect(specs.first { $0.label == "MODEM" }?.effect.isEmpty == true)
    }

    @Test func theServersHardwareShowsAtItsDepth() throws {
        var (engine, state) = start(["telnet", "ftp-anon", "smb-null", "phish"])
        #expect(value("HOST", engine, state) == Self.rig.host)
        #expect(value("CPU", engine, state) == nil)
        #expect(value("RAM", engine, state) == nil)
        #expect(value("ORG", engine, state) == nil)
        let opener = try #require(
            state.hand.indices.first { index in
                engine.rejection(of: .play(handIndex: index), in: state) == nil && state.hand[index].cardID != "phish"
            })
        let events: [BreachEvent]
        (state, events) = engine.apply(.play(handIndex: opener), to: state)
        #expect(value("CPU", engine, state) == Self.rig.cpu)
        #expect(events.contains(.specsLearned(["CPU 68040/33"])))
        #expect(value("RAM", engine, state) == nil)
        let phish = try #require(state.hand.firstIndex { $0.cardID == "phish" })
        state = engine.apply(.play(handIndex: phish), to: state).0
        #expect(value("RAM", engine, state) == "16 MB")
        #expect(value("ORG", engine, state) == nil)
    }

    @Test func whatWasLearnedStaysWhenTheAccessIsLost() throws {
        for seed in UInt64(0)..<200 {
            var (engine, state) = start(["telnet", "ftp-anon", "smb-null"], seed: seed)
            guard
                let opener = state.hand.indices.first(where: {
                    engine.rejection(of: .play(handIndex: $0), in: state) == nil
                })
            else { continue }
            state = engine.apply(.play(handIndex: opener), to: state).0
            for _ in 0..<6 where !state.isOver && !state.access.isEmpty {
                state = engine.apply(.endTurn, to: state).0
            }
            guard !state.isOver, state.access.isEmpty else { continue }
            #expect(value("CPU", engine, state) == Self.rig.cpu)
            return
        }
        #expect(Bool(false), "no seed lost the foothold")
    }

    @Test func aHiddenPolicyShowsBothPasswords() throws {
        let (engine, state) = start(["telnet"])
        let policy = try #require(engine.serverPanel(state).first { $0.label == "POLICY" })
        #expect(policy.value == nil)
        #expect(policy.effect == "PASSWORD \(content.password.weak) OR \(content.password.strong)")
    }

    @Test func aRoleWithoutHardwareOrWithAnUnknownOrgFailsValidation() throws {
        var bad = content
        bad.serverRig.roles[0].orgs = ["nobody"]
        bad.serverRig.roles.removeLast()
        bad.serverRig.reveal[0].depth = content.maxDepth + 1
        #expect(pack.validateBreach(bad).count >= 3)
    }
}
