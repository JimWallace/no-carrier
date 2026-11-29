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
    func start(
        _ cards: [String], role: String = "kiosk", seed: UInt64 = 3, opening: Int? = nil, perTurn: Int = 0
    ) -> (BreachEngine, BreachState) {
        let engine = BreachEngine(content: rich(opening: opening ?? cards.count, perTurn: perTurn))
        return (engine, engine.start(seed: seed, roleID: role, deck: cards, owned: 0, regions: true).0)
    }

    /// The bundled content with energy to spare and the given draws.
    func rich(opening: Int, perTurn: Int) -> BreachContent {
        var rich = content
        rich.regions?.startEnergy = 30
        rich.regions?.maxEnergy = 30
        rich.regions?.openingHand = opening
        rich.regions?.drawPerTurn = perTurn
        rich.regions?.maxHand = 30
        return rich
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
        var strong = rich(opening: 2, perTurn: 0)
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
        let deck = Array(repeating: "port-knock", count: 12) + ["wait-for-admin"]
        var (engine, state) = start(deck, seed: seed, opening: 3, perTurn: 2)
        var closed: [String]?
        while !state.isOver {
            for id in ["port-knock", "wait-for-admin"] {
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
            let deck = Array(repeating: "port-knock", count: 14)
            var (engine, state) = start(deck, role: "corporate", seed: seed, opening: 2, perTurn: 2)
            while !state.isOver {
                if !state.access.contains("foothold") {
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

    @Test func theOpeningHandIsThreeAndOneCardComesEachTurn() throws {
        let regions = try #require(content.regions)
        let engine = BreachEngine(content: content)
        let deck = Array(repeating: "brute-force", count: 10)
        var state = engine.start(seed: 3, roleID: "kiosk", deck: deck, owned: 0, regions: true).0
        #expect(state.hand.count == regions.openingHand + regions.drawPerTurn)
        state = engine.apply(.endTurn, to: state).0
        #expect(state.hand.count == regions.openingHand + 2 * regions.drawPerTurn)
    }

    @Test func theHandIsKeptAndTheDeckNeverReshuffles() throws {
        let engine = BreachEngine(content: rich(opening: 2, perTurn: 1))
        var state = engine.start(
            seed: 3, roleID: "kiosk", deck: ["brute-force", "brute-force", "port-knock"], owned: 0, regions: true
        ).0
        state = try play("port-knock", engine, state).0
        let kept = state.hand.map(\.uid)
        let (next, events) = engine.apply(.endTurn, to: state)
        #expect(next.hand.map(\.uid) == kept)
        #expect(!events.contains { if case .handDiscarded = $0 { true } else { false } })
        #expect(!events.contains { if case .reshuffled = $0 { true } else { false } })
        #expect(next.drawPile.isEmpty)
    }

    @Test func energyRampsWithTheTurn() throws {
        let regions = try #require(content.regions)
        let engine = BreachEngine(content: content)
        var state = engine.start(seed: 3, roleID: "kiosk", deck: ["brute-force"], owned: 0, regions: true).0
        #expect(state.energy == regions.startEnergy)
        state = engine.apply(.endTurn, to: state).0
        state = engine.apply(.endTurn, to: state).0
        #expect(state.energy == min(regions.startEnergy + 2, regions.maxEnergy))
    }

    @Test func aWormHitsEveryLockYouDoNotHoldEachTurn() throws {
        let (engine, state) = start(["worm"])
        let before = try #require(state.regionLeft)
        let running = try play("worm", engine, state).0
        let (after, events) = engine.apply(.endTurn, to: running)
        let hits = events.filter { if case .regionHit(_, "WORM", 2, _) = $0 { true } else { false } }
        #expect(hits.count == 2)
        #expect(after.regionLeft?.first == (before.first ?? 0) - 2)
        #expect(after.password == state.password - 2)
    }

    @Test(arguments: 1...60 as ClosedRange<UInt64>)
    func aRootkitKeepsTheSysopFromTakingRegions(seed: UInt64) throws {
        var deck = ["rootkit"] + Array(repeating: "port-knock", count: 3)
        deck += ["overflow", "payload"]
        var (engine, state) = start(deck, role: "corporate", seed: seed)
        state = try play("rootkit", engine, state).0
        state = try play("port-knock", engine, state).0
        state = try play("overflow", engine, state).0
        state = try play("payload", engine, state).0
        while !state.isOver {
            let (next, events) = engine.apply(.endTurn, to: state)
            #expect(!events.contains { if case .regionLost = $0 { true } else { false } })
            state = next
        }
    }

    @Test func privEscHitsHarderForEveryRegionHeld() throws {
        let (engine, state) = start(["port-knock", "brute-force", "brute-force", "priv-esc"])
        var held = try play("port-knock", engine, state).0
        held = try play("brute-force", engine, held).0
        held = try play("brute-force", engine, held).0
        let count = engine.heldRegions(held).count
        let (_, events) = try play("priv-esc", engine, held)
        let card = try #require(content.card("priv-esc"))
        let expected = 2 + (card.bonusPerHeld ?? 0) * count
        #expect(events.contains { if case .regionHit("SYSTEM", _, expected, _) = $0 { true } else { false } })
    }

    @Test func zeroDayHitsEveryLock() throws {
        let (engine, state) = start(["zero-day"])
        let (after, _) = try play("zero-day", engine, state)
        #expect(after.access.contains("foothold"))
        #expect(after.access.contains("shell"))
        let card = try #require(content.card("zero-day"))
        #expect(engine.regionRules(card) == "EVERY LOCK -10.")
    }

    @Test func aRegionBreachOffersFromItsOwnPool() throws {
        let engine = BreachEngine(content: content)
        let pool = try #require(content.regions?.pool)
        #expect(engine.rewardOffer(seed: 9, regions: true).allSatisfy(pool.contains))
    }

    @Test func theRigSaysTheRegionBreachRampsAndKeepsItsHand() throws {
        let engine = BreachEngine(content: content)
        let state = engine.start(seed: 3, roleID: "kiosk", regions: true).0
        let regions = try #require(content.regions)
        let effects = engine.rigSpecs(for: state).map(\.effect)
        #expect(effects.contains("ENERGY \(regions.startEnergy)-\(regions.maxEnergy)"))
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
