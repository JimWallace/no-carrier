import CarrierCore
import TestSupport
import Testing

/// The breach's rules (addendum 04), one test each.
@Suite struct BreachEngineTests {
    let content: BreachContent
    let engine: BreachEngine

    init() throws {
        content = try #require(try BundledContent.load().breach)
        engine = BreachEngine(content: content)
    }

    /// A breach whose hand holds exactly `cards`, with energy to spare.
    func start(
        _ cards: [String], role: String = "corporate", seed: UInt64 = 3, owned: Int = 0, energy: Int = 30
    ) -> (BreachEngine, BreachState) {
        var rich = content
        rich.energy = energy
        rich.handSize = cards.count
        let engine = BreachEngine(content: rich)
        return (engine, engine.start(seed: seed, roleID: role, deck: cards, owned: owned).0)
    }

    func index(_ id: String, _ state: BreachState) throws -> Int {
        try #require(state.hand.firstIndex { $0.cardID == id })
    }

    /// Plays the first program in hand that can run and gives a foothold.
    func foothold(_ engine: BreachEngine, _ state: BreachState) throws -> BreachState {
        let opener = try #require(
            state.hand.indices.first { index in
                engine.rejection(of: .play(handIndex: index), in: state) == nil
                    && (engine.content.card(state.hand[index].cardID)?.given.contains("foothold") ?? false)
            })
        return engine.apply(.play(handIndex: opener), to: state).0
    }

    static let openers = ["telnet", "ftp-anon", "smb-null"]

    @Test(arguments: 0..<30 as Range<UInt64>)
    func aServerGetsItsOSSomeServicesAPolicyAKernelAndNeighbours(seed: UInt64) throws {
        let (state, _) = engine.start(seed: seed, roleID: "corporate")
        let role = try #require(content.role("corporate"))
        let os = try #require(content.os(state.server.osID))
        #expect(role.osFamilies.contains(os.id))
        let services = state.server.tags.filter { $0.hasPrefix("svc:") }
        #expect((role.services.min...role.services.max).contains(services.count))
        #expect(services.allSatisfy(os.services.contains))
        #expect(state.server.tags.filter { $0.hasPrefix("policy:") }.count == 1)
        #expect(state.server.tags.filter { $0.hasPrefix("kernel:") }.count == 1)
        #expect((role.ownedNeighbours.min...role.ownedNeighbours.max).contains(state.server.ownedNeighbours))
    }

    @Test func thePasswordIsWeakOrStrongByPolicy() {
        for seed in UInt64(0)..<20 {
            let state = engine.start(seed: seed, roleID: "corporate").0
            let expected = state.server.has("policy:weak") ? content.password.weak : content.password.strong
            #expect(state.password == expected)
        }
    }

    @Test func hiddenPropertiesAndThePasswordStartUnknown() {
        let (state, _) = engine.start(seed: 4, roleID: "corporate")
        #expect(!state.known.contains { $0.hasPrefix("policy:") || $0.hasPrefix("kernel:") })
        #expect(engine.passwordLeft(state) == nil)
    }

    @Test func theSameSeedGivesTheSameServerAndHand() {
        #expect(engine.start(seed: 9, roleID: "root").0 == engine.start(seed: 9, roleID: "root").0)
    }

    @Test func aProgramNeedsItsAccess() {
        let (engine, state) = start(["brute-force"])
        #expect(engine.apply(.play(handIndex: 0), to: state).1 == [.rejected(.missingAccess)])
    }

    @Test func bruteForceChipsThePasswordAndAtNothingGivesLogin() throws {
        var (engine, state) = start(Self.openers + Array(repeating: "brute-force", count: 8))
        state = try foothold(engine, state)
        var plays = 0
        while !state.access.contains("login") && plays < 8 {
            let before = state.password
            state = engine.apply(.play(handIndex: try index("brute-force", state)), to: state).0
            #expect(state.password == max(0, before - 3))
            plays += 1
        }
        #expect(state.access.contains("login"))
        #expect(plays == (state.passwordMax + 2) / 3)
    }

    @Test func aGambleOnAWeakPolicyRevealsThePolicyAndItsStrength() throws {
        var (engine, state) = start(Self.openers + ["dictionary"])
        state = try foothold(engine, state)
        state = engine.apply(.play(handIndex: try index("dictionary", state)), to: state).0
        #expect(engine.passwordLeft(state) != nil)
        if state.server.has("policy:weak") {
            #expect(state.access.contains("login"))
        } else {
            #expect(state.password == state.passwordMax)
        }
    }

    @Test func aPayloadNeedsASetupThisTurnAndASetupLastsOnlyTheTurn() throws {
        var (engine, state) = start(Self.openers + ["phish", "overflow", "payload", "payload"])
        state = try foothold(engine, state)
        state = engine.apply(.play(handIndex: try index("phish", state)), to: state).0
        #expect(engine.apply(.play(handIndex: try index("payload", state)), to: state).1 == [.rejected(.needsSetup)])
        state = engine.apply(.play(handIndex: try index("overflow", state)), to: state).0
        #expect(state.primed)
        let fired = engine.apply(.play(handIndex: try index("payload", state)), to: state).0
        #expect(fired.access.contains("shell"))
        #expect(!fired.primed)
        let ended = engine.apply(.endTurn, to: state).0
        #expect(!ended.primed)
    }

    @Test func aKeyloggerChipsEachTurnFromRAM() throws {
        var (engine, state) = start(Self.openers + ["keylogger"])
        state = try foothold(engine, state)
        state = engine.apply(.play(handIndex: try index("keylogger", state)), to: state).0
        #expect(state.daemons.map(\.cardID) == ["keylogger"])
        let before = state.password
        state = engine.apply(.endTurn, to: state).0
        #expect(state.password == before - 2)
    }

    @Test func waitForAdminGivesRootAfterItsTurns() throws {
        for seed in UInt64(0)..<100 {
            var (engine, state) = start(["web-shell", "wait-for-admin"], role: "kiosk", seed: seed)
            guard state.server.has("svc:http") else { continue }
            state = engine.apply(.play(handIndex: try index("web-shell", state)), to: state).0
            state = engine.apply(.play(handIndex: try index("wait-for-admin", state)), to: state).0
            for _ in 0..<2 where !state.isOver {
                state = engine.apply(.endTurn, to: state).0
                #expect(!state.access.contains("root"))
            }
            guard !state.isOver, state.access.contains("shell") else { continue }
            state = engine.apply(.endTurn, to: state).0
            #expect(state.outcome == .rooted)
            return
        }
        #expect(Bool(false), "no seed kept the shell for three turns")
    }

    @Test func trustHopNeedsAnOwnedNeighbour() throws {
        let (engine, alone) = start(["trust-hop"], owned: 0)
        #expect(engine.refusal(try #require(content.card("trust-hop")), in: alone) == .needsOwned)
        let (_, helped) = start(["trust-hop"], owned: 1)
        #expect(engine.refusal(try #require(content.card("trust-hop")), in: helped) == .missingAccess)
    }

    @Test func botnetChipsPerOwnedNeighbour() throws {
        var (engine, state) = start(Self.openers + ["botnet"], owned: 2)
        state = try foothold(engine, state)
        let before = state.password
        state = engine.apply(.play(handIndex: try index("botnet", state)), to: state).0
        #expect(state.password == max(0, before - 6))
    }

    @Test func pivotHalvesTheNoiseForTheTurn() throws {
        var (engine, state) = start(["pivot", "smb-null", "ftp-anon", "telnet", "web-shell"], owned: 1)
        state = engine.apply(.play(handIndex: try index("pivot", state)), to: state).0
        #expect(state.halfLoud)
        let opener = try #require(
            state.hand.indices.first { engine.rejection(of: .play(handIndex: $0), in: state) == nil })
        let card = try #require(content.card(state.hand[opener].cardID))
        let after = engine.apply(.play(handIndex: opener), to: state).0
        #expect(after.alarm - state.alarm == card.loud * content.loudAlarm / 2)
        #expect(!engine.apply(.endTurn, to: after).0.halfLoud)
    }

    @Test func aHiddenPropertyAgainstAProgramMakesItFailAndBecomesKnown() throws {
        for seed in UInt64(0)..<200 {
            var (engine, state) = start(["web-shell", "kernel-exploit"], role: "root", seed: seed)
            guard state.server.has("svc:http"), state.server.has("kernel:patched") else { continue }
            state = engine.apply(.play(handIndex: try index("web-shell", state)), to: state).0
            let (after, events) = engine.apply(.play(handIndex: try index("kernel-exploit", state)), to: state)
            #expect(events.contains { if case .fizzled = $0 { true } else { false } })
            #expect(after.known.contains("kernel:patched"))
            #expect(!after.access.contains("root"))
            return
        }
        #expect(Bool(false), "no seed gave HTTP and a patched kernel")
    }

    @Test func nmapRevealsEveryHiddenProperty() throws {
        let (engine, state) = start(["nmap"])
        let (after, _) = engine.apply(.play(handIndex: 0), to: state)
        #expect(Set(after.known) == Set(after.server.tags))
        #expect(engine.refusal(try #require(content.card("nmap")), in: after) == .nothingToGain)
    }

    @Test func jackingOutKeepsThePrizeForTheDepthHeld() throws {
        let (engine, state) = start(Self.openers)
        let reached = try foothold(engine, state)
        let (out, events) = engine.apply(.jackOut, to: reached)
        let prize = try #require(content.prize(atDepth: 1))
        #expect(out.outcome == .jackedOut(depth: 1))
        #expect(engine.prize(of: out) == prize)
        #expect(events.contains(.ended(.jackedOut(depth: 1), prize: prize.name)))
    }

    @Test func aBankedPrizeStaysWhenTheAccessIsLost() throws {
        var harsh = content
        harsh.sysop.intents = [
            BreachIntent(id: "close", label: "CLOSES", minDepth: 0, removes: ["foothold", "files", "hashes"])
        ]
        let engine = BreachEngine(content: harsh)
        var state = engine.start(seed: 3, roleID: "root", deck: Self.openers + ["web-shell"]).0
        state = try foothold(engine, state)
        state = engine.apply(.endTurn, to: state).0
        #expect(engine.depth(state) == 0)
        #expect(engine.prize(of: state)?.depth == 1)
        let out = engine.apply(.jackOut, to: state).0
        #expect(engine.prize(of: out)?.depth == 1)
    }

    @Test func aQuietBreachLeavesABackdoorAndALoudOneAlertsTheOrg() throws {
        let (engine, state) = start(Self.openers)
        let quiet = engine.apply(.jackOut, to: try foothold(engine, state)).0
        try #require(quiet.alarm <= content.aftermath.quietAlarm)
        #expect(engine.aftermath(of: quiet).contains("QUIET: A BACKDOOR STAYS OPEN"))
        var loudContent = content
        loudContent.aftermath.loudAlarm = 0
        let loudEngine = BreachEngine(content: loudContent)
        #expect(loudEngine.aftermath(of: quiet).contains("LOUD: THE ORG IS ON WATCH"))
    }

    @Test func aPasswordGotThroughPeopleWorksAcrossTheOrg() throws {
        var (engine, state) = start(Self.openers + ["phish"])
        state = try foothold(engine, state)
        state = engine.apply(.play(handIndex: try index("phish", state)), to: state).0
        #expect(state.socialLogin)
        let out = engine.apply(.jackOut, to: state).0
        #expect(engine.aftermath(of: out).contains("THE PASSWORD WORKS ACROSS THE ORG"))
    }

    @Test func aTraceKeepsOnlyWhatWasBanked() throws {
        var loud = content
        loud.alarm.max = 1
        let engine = BreachEngine(content: loud)
        let state = engine.start(seed: 3, roleID: "corporate", deck: ["ftp-anon", "smb-null", "web-shell"]).0
        let playable = try #require(
            state.hand.indices.first { engine.rejection(of: .play(handIndex: $0), in: state) == nil })
        let (after, _) = engine.apply(.play(handIndex: playable), to: state)
        #expect(after.outcome == .traced)
        #expect(engine.prize(of: after)?.depth == 1)
        #expect(engine.aftermath(of: after).isEmpty)
    }

    @Test func theSysopActsOnItsTurnAndCanTakeAccessAway() throws {
        var harsh = content
        harsh.sysop.intents = [BreachIntent(id: "close", label: "CLOSES", minDepth: 0, removes: ["foothold"])]
        let engine = BreachEngine(content: harsh)
        var state = engine.start(seed: 3, roleID: "root", deck: Self.openers + ["web-shell"]).0
        state = try foothold(engine, state)
        let (after, events) = engine.apply(.endTurn, to: state)
        #expect(!after.access.contains("foothold"))
        #expect(events.contains { if case .sysopActs = $0 { true } else { false } })
    }

    @Test func rotatingPasswordsTakesTheLoginAndRefillsTheMeter() throws {
        var rotator = content
        var rotate = BreachIntent(id: "rotate", label: "ROTATES", minDepth: 0, removes: ["login"])
        rotate.resetsPassword = true
        rotator.sysop.intents = [rotate]
        rotator.energy = 30
        rotator.handSize = 4
        let engine = BreachEngine(content: rotator)
        var state = engine.start(seed: 3, roleID: "root", deck: Self.openers + ["phish"]).0
        state = try foothold(engine, state)
        state = engine.apply(.play(handIndex: try index("phish", state)), to: state).0
        #expect(state.access.contains("login"))
        let after = engine.apply(.endTurn, to: state).0
        #expect(!after.access.contains("login"))
        #expect(after.password == after.passwordMax)
    }

    @Test func aPatchDoesNotRevealAKernelTheyDidNotKnow() throws {
        var patcher = content
        patcher.sysop.intents = [
            BreachIntent(id: "patch", label: "PATCHES", minDepth: 0, patches: "kernel:old", to: "kernel:patched")
        ]
        let engine = BreachEngine(content: patcher)
        for seed in UInt64(0)..<100 {
            let state = engine.start(seed: seed, roleID: "root").0
            guard state.server.has("kernel:old") else { continue }
            let after = engine.apply(.endTurn, to: state).0
            #expect(after.server.has("kernel:patched"))
            #expect(!after.known.contains { $0.hasPrefix("kernel:") })
            return
        }
        #expect(Bool(false), "no seed gave an old kernel")
    }

    @Test func goingDeeperEscalatesThePlanButKeepsItsClock() throws {
        var slow = content
        slow.roles = slow.roles.map { role in
            var role = role
            role.sysopEvery = 3
            return role
        }
        let engine = BreachEngine(content: slow)
        var state = engine.start(seed: 3, roleID: "corporate", deck: Self.openers + ["web-shell"]).0
        state = engine.apply(.endTurn, to: state).0
        let clock = state.sysopIn
        let (after, events) = engine.apply(
            .play(
                handIndex: try #require(
                    state.hand.indices.first { engine.rejection(of: .play(handIndex: $0), in: state) == nil })),
            to: state)
        #expect(after.sysopIn == clock)
        #expect((after.sysopPlan?.minDepth ?? 0) > 0)
        #expect(events.contains { if case .sysopPlans = $0 { true } else { false } })
    }

    @Test func aProgramForAnotherSystemIsRefused() throws {
        let sudo = try #require(content.card("sudo-misuse"))
        for seed in UInt64(0)..<100 {
            let (engine, state) = start(["sudo-misuse"], seed: seed)
            guard !sudo.oneOfTags.contains(where: state.server.has) else { continue }
            #expect(engine.refusal(sudo, in: state) == .wrongSystem)
            return
        }
        #expect(Bool(false), "no seed gave a server that SUDO MISUSE cannot run on")
    }

    @Test func aFullRAMRefusesAnotherDaemon() throws {
        var (engine, state) = start(Self.openers + ["keylogger", "keylogger", "keylogger"])
        state = try foothold(engine, state)
        for _ in 0..<content.ram {
            state = engine.apply(.play(handIndex: try index("keylogger", state)), to: state).0
        }
        #expect(state.daemons.count == content.ram)
        #expect(engine.apply(.play(handIndex: try index("keylogger", state)), to: state).1 == [.rejected(.ramFull)])
    }

    @Test func aWaitingDaemonWhoseAccessIsGoneUnloads() throws {
        for seed in UInt64(0)..<300 {
            var (engine, state) = start(["web-shell", "wait-for-admin"], role: "kiosk", seed: seed)
            guard state.server.has("svc:http") else { continue }
            state = engine.apply(.play(handIndex: try index("web-shell", state)), to: state).0
            state = engine.apply(.play(handIndex: try index("wait-for-admin", state)), to: state).0
            var events: [BreachEvent] = []
            for _ in 0..<3 where !state.isOver {
                (state, events) = engine.apply(.endTurn, to: state)
            }
            guard !state.isOver, !state.access.contains("shell") else { continue }
            #expect(state.daemons.isEmpty)
            #expect(events.contains(.daemonFired(card: "WAIT FOR ADMIN", gained: [])))
            #expect((state.hand + state.drawPile + state.discardPile).contains { $0.cardID == "wait-for-admin" })
            return
        }
        #expect(Bool(false), "no seed lost the shell before the daemon was due")
    }

    @Test func breachValidationRejectsBadNumbers() throws {
        var bad = content
        bad.ram = 0
        bad.aftermath.quietAlarm = bad.aftermath.loudAlarm + 1
        bad.roles[0].ownedNeighbours.min = 2
        bad.roles[0].ownedNeighbours.max = 1
        let errors = try BundledContent.load().validateBreach(bad)
        #expect(errors.count >= 3)
    }

    @Test func everyCardsTextFitsInTenWords() {
        for card in content.cards {
            #expect(engine.rules(card).split(separator: " ").count <= 10, "\(card.id): \(engine.rules(card))")
        }
    }

    @Test func theBundledBreachContentValidates() throws {
        #expect(try BundledContent.load().validateBreach(content).isEmpty)
    }

    @Test func endingTheTurnDiscardsTheWholeHand() {
        let (state, _) = engine.start(seed: 3, roleID: "corporate", owned: 0)
        let hand = state.hand.map(\.uid)
        let (next, events) = engine.apply(.endTurn, to: state)
        #expect(events.contains(.handDiscarded(count: hand.count)))
        #expect(hand.allSatisfy { uid in next.discardPile.contains { $0.uid == uid } })
        #expect(next.hand.count == content.handSize)
        #expect(next.hand.allSatisfy { card in !hand.contains(card.uid) })
    }

    @Test func aRewardOfferIsDistinctProgramsFromThePool() {
        let offer = engine.rewardOffer(seed: 42)
        #expect(offer.count == content.run.offered)
        #expect(Set(offer).count == offer.count)
        #expect(offer.allSatisfy(content.run.pool.contains))
        #expect(engine.rewardOffer(seed: 42) == offer)
    }

    @Test func aRunNamesRealServersAndPrograms() throws {
        var bad = content
        bad.run.servers.append("mainframe")
        bad.run.pool.append("no-such-program")
        bad.run.offered = bad.run.pool.count + 1
        let errors = try BundledContent.load().validateBreach(bad)
        #expect(errors.contains(.unknownCard(id: "no-such-program", referencedBy: "breach.run.pool")))
        #expect(errors.count >= 3)
    }

    @Test func theStarterDeckNeedsNoServiceOrSystem() throws {
        // A starting deck that can reach ROOT on any server: no program in
        // it depends on a service, an OS or a hidden property.
        for id in content.starterDeck {
            let card = try #require(content.card(id))
            #expect(card.neededTags.isEmpty && card.oneOfTags.isEmpty && card.neededOwned == 0, "\(id)")
        }
    }
}
