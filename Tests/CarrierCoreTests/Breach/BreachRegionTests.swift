import CarrierCore
import TestSupport
import Testing

/// The region breach's rules (addendum 05), one test each.
@Suite struct BreachRegionTests {
    let content: BreachContent

    init() throws {
        content = try #require(try BundledContent.load().breach)
    }

    /// A region breach whose hand holds exactly `cards` every turn, with
    /// energy to spare.
    func start(_ cards: [String], role: String = "kiosk", seed: UInt64 = 3) -> (BreachEngine, BreachState) {
        var rich = content
        rich.energy = 30
        rich.handSize = cards.count
        let engine = BreachEngine(content: rich)
        return (engine, engine.start(seed: seed, roleID: role, deck: cards, owned: 0, regions: true).0)
    }

    func play(_ id: String, _ engine: BreachEngine, _ state: BreachState) throws -> (BreachState, [BreachEvent]) {
        let index = try #require(state.hand.firstIndex { $0.cardID == id })
        return engine.apply(.play(handIndex: index), to: state)
    }

    @Test func aRegionBreachStartsWithThreeLocksAndAChainBreachWithNone() throws {
        let (engine, state) = start(["port-knock"])
        let regions = try #require(content.regions)
        #expect(state.regionLeft?.count == regions.list.count)
        #expect(state.regionLeft?.first == regions.list.first?.strength)
        let chain = BreachEngine(content: content).start(seed: 3, roleID: "kiosk").0
        #expect(chain.regionLeft == nil)
        #expect(engine.isRegionBreach(state))
    }

    @Test func anyRegionCanBeHitFirst() throws {
        let (engine, state) = start(["overflow", "payload"])
        let (primed, _) = try play("overflow", engine, state)
        let (_, events) = try play("payload", engine, primed)
        #expect(events.contains { if case .regionHit("SYSTEM", _, 6, _) = $0 { true } else { false } })
    }

    @Test func aLockAtNothingGivesTheRegion() throws {
        var strong = content
        strong.energy = 30
        strong.handSize = 2
        strong.regions?.list[0].strength = 8
        let engine = BreachEngine(content: strong)
        let state = engine.start(seed: 3, roleID: "kiosk", deck: ["port-knock", "port-knock"], owned: 0, regions: true)
            .0
        let (once, _) = try play("port-knock", engine, state)
        #expect(!once.access.contains("foothold"))
        let (twice, events) = try play("port-knock", engine, once)
        #expect(twice.access.contains("foothold"))
        #expect(events.contains(.regionTaken(region: "NETWORK")))
    }

    @Test func accountsIsThePasswordMeter() throws {
        let (engine, state) = start(["brute-force"])
        let (after, _) = try play("brute-force", engine, state)
        let index = engine.regionList.firstIndex { $0.isPassword }
        let accounts = try #require(index)
        #expect(after.regionLeft?[accounts] == after.password)
        #expect(after.password == state.password - 3)
    }

    @Test func theWindowClosingWithTooFewRegionsDropsTheLine() {
        var (engine, state) = start(["port-knock"])
        while !state.isOver { state = engine.apply(.endTurn, to: state).0 }
        #expect(state.turn == engine.window)
        #expect(state.outcome == .traced)
    }

    @Test(arguments: 1...12 as ClosedRange<UInt64>)
    func theWindowClosingWithEnoughRegionsGivesRoot(seed: UInt64) throws {
        var (engine, state) = start(["port-knock", "port-knock", "wait-for-admin"], seed: seed)
        var closed: [String]?
        while !state.isOver {
            for id in ["port-knock", "port-knock", "wait-for-admin"] {
                if let index = state.hand.firstIndex(where: { $0.cardID == id }),
                    engine.rejection(of: .play(handIndex: index), in: state) == nil
                {
                    state = engine.apply(.play(handIndex: index), to: state).0
                }
            }
            let (next, events) = engine.apply(.endTurn, to: state)
            for case .windowClosed(let held, _) in events { closed = held }
            state = next
        }
        let held = try #require(closed)
        #expect(state.outcome == (held.count >= 2 ? .rooted : .traced))
    }

    @Test func theSysopTakingARegionBackResetsItsLock() throws {
        for seed in 1...60 as ClosedRange<UInt64> {
            var (engine, state) = start(["port-knock", "port-knock"], role: "corporate", seed: seed)
            while !state.isOver {
                if !state.access.contains("foothold") {
                    state = try play("port-knock", engine, state).0
                    state = try play("port-knock", engine, state).0
                }
                let (next, events) = engine.apply(.endTurn, to: state)
                state = next
                if events.contains(.regionLost(region: "NETWORK")) {
                    #expect(state.regionLeft?.first == state.regionMax?.first)
                    #expect(!state.access.contains("foothold"))
                    return
                }
            }
        }
        #expect(Bool(false), "no seed in 1...60 lets the sysop close a port")
    }

    @Test func waitForAdminBreaksSystemOnlyWhenItsTimeIsUp() throws {
        let (engine, state) = start(["wait-for-admin"])
        let (after, events) = try play("wait-for-admin", engine, state)
        #expect(!events.contains { if case .regionHit = $0 { true } else { false } })
        #expect(!after.access.contains("shell"))
    }

    @Test func waitForAdminSaysWhichRegionItBroke() throws {
        var (engine, state) = start(["wait-for-admin"])
        state = try play("wait-for-admin", engine, state).0
        var fired: [String]?
        while fired == nil && !state.isOver {
            let (next, events) = engine.apply(.endTurn, to: state)
            for case .daemonFired(_, let gained) in events { fired = gained }
            state = next
        }
        #expect(fired == ["SYSTEM"])
    }

    @Test func noProgramGivesRootInARegionBreach() throws {
        let (engine, state) = start(["wait-for-admin"])
        let (after, _) = try play("wait-for-admin", engine, state)
        #expect(!after.access.contains("root"))
    }

    @Test func regionCardTextNamesTheLockItHits() throws {
        let engine = BreachEngine(content: content)
        let knock = try #require(content.card("port-knock"))
        #expect(engine.regionRules(knock) == "NETWORK -4.")
    }
}
