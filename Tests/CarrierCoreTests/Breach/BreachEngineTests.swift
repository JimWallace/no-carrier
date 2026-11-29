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

    /// A breach whose hand holds `cards` in order, with energy to spare.
    func start(_ cards: [String], role: String = "corporate", seed: UInt64 = 3) -> BreachState {
        var rich = content
        rich.energy = 30
        rich.handSize = cards.count
        return BreachEngine(content: rich).start(seed: seed, roleID: role, deck: cards).0
    }

    func index(_ id: String, _ state: BreachState) throws -> Int {
        try #require(state.hand.firstIndex { $0.cardID == id })
    }

    @Test(arguments: 0..<30 as Range<UInt64>)
    func aServerGetsItsOSTagsSomeServicesAndAPolicyAndKernel(seed: UInt64) throws {
        let (state, _) = engine.start(seed: seed, roleID: "corporate")
        let role = try #require(content.role("corporate"))
        let os = try #require(content.os(state.server.osID))
        #expect(role.osFamilies.contains(os.id))
        let services = state.server.tags.filter { $0.hasPrefix("svc:") }
        #expect((role.services.min...role.services.max).contains(services.count))
        #expect(services.allSatisfy(os.services.contains))
        #expect(state.server.tags.filter { $0.hasPrefix("policy:") }.count == 1)
        #expect(state.server.tags.filter { $0.hasPrefix("kernel:") }.count == 1)
    }

    @Test func hiddenPropertiesStartUnknown() {
        let (state, _) = engine.start(seed: 4, roleID: "corporate")
        #expect(!state.known.contains { $0.hasPrefix("policy:") || $0.hasPrefix("kernel:") })
        #expect(state.known.contains { $0.hasPrefix("os:") })
    }

    @Test func theSameSeedGivesTheSameServerAndHand() {
        #expect(engine.start(seed: 9, roleID: "root").0 == engine.start(seed: 9, roleID: "root").0)
    }

    @Test func aProgramNeedsItsAccess() throws {
        let state = start(["remote-login"])
        let refused = engine.apply(.play(handIndex: 0), to: state).1
        #expect(refused == [.rejected(.missingAccess)])
    }

    @Test func aProgramForAnotherSystemIsRefused() throws {
        var found: BreachState?
        for seed in UInt64(0)..<50 {
            let state = start(["sudo-misuse", "web-shell"], seed: seed)
            if state.server.osID == "panes" || state.server.osID == "cortland" {
                found = state
                break
            }
        }
        let state = try #require(found)
        #expect(engine.refusal(try #require(content.card("sudo-misuse")), in: state) != nil)
    }

    @Test func runningAProgramGivesAccessAndNoise() throws {
        for seed in UInt64(0)..<50 {
            let state = start(["telnet", "ftp-anon", "smb-null", "web-shell"], seed: seed)
            guard
                let playable = state.hand.indices.first(where: {
                    engine.rejection(of: .play(handIndex: $0), in: state) == nil
                })
            else { continue }
            let card = try #require(content.card(state.hand[playable].cardID))
            let (after, _) = engine.apply(.play(handIndex: playable), to: state)
            #expect(card.given.allSatisfy(after.access.contains))
            #expect(after.alarm == card.loud * content.loudAlarm)
            #expect(engine.depth(after) >= 1)
            return
        }
        #expect(Bool(false), "no seed offered a foothold")
    }

    @Test func aHiddenPropertyAgainstAProgramMakesItFailAndBecomesKnown() throws {
        for seed in UInt64(0)..<200 {
            var state = start(["web-shell", "kernel-exploit"], role: "root", seed: seed)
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
        let state = start(["nmap"])
        let (after, _) = engine.apply(.play(handIndex: 0), to: state)
        #expect(Set(after.known) == Set(after.server.tags))
        #expect(engine.refusal(try #require(content.card("nmap")), in: after) == .nothingToGain)
    }

    @Test func jackingOutKeepsThePrizeForTheDepthHeld() throws {
        let state = start(["telnet", "ftp-anon", "smb-null", "web-shell"])
        let playable = try #require(
            state.hand.indices.first {
                engine.rejection(of: .play(handIndex: $0), in: state) == nil
            })
        let reached = engine.apply(.play(handIndex: playable), to: state).0
        let (out, events) = engine.apply(.jackOut, to: reached)
        let prize = try #require(content.prize(atDepth: engine.depth(reached)))
        #expect(out.outcome == .jackedOut(depth: engine.depth(reached)))
        #expect(engine.prize(of: out) == prize)
        #expect(events == [.ended(.jackedOut(depth: engine.depth(reached)), prize: prize.name)])
    }

    @Test func aTraceKeepsOnlyWhatWasBanked() throws {
        var loud = content
        loud.alarm.max = 1
        let engine = BreachEngine(content: loud)
        let state = engine.start(seed: 3, roleID: "corporate", deck: ["telnet", "ftp-anon", "smb-null", "web-shell"]).0
        let playable = try #require(
            state.hand.indices.first {
                engine.rejection(of: .play(handIndex: $0), in: state) == nil
                    && (loud.card(state.hand[$0].cardID)?.loud ?? 0) > 0
            })
        let (after, _) = engine.apply(.play(handIndex: playable), to: state)
        #expect(after.outcome == .traced)
        // RECON banks on reaching a foothold; nothing deeper survives.
        #expect(engine.prize(of: after)?.depth == 1)
    }

    @Test func reachingRootEndsTheBreach() throws {
        for seed in UInt64(0)..<200 {
            var state = start(["web-shell", "token-forge", "sudo-misuse"], seed: seed)
            guard state.server.has("svc:http") else { continue }
            state = engine.apply(.play(handIndex: try index("web-shell", state)), to: state).0
            guard
                let finisher = state.hand.indices.first(where: {
                    engine.rejection(of: .play(handIndex: $0), in: state) == nil
                })
            else { continue }
            let (after, _) = engine.apply(.play(handIndex: finisher), to: state)
            #expect(after.outcome == .rooted)
            #expect(engine.prize(of: after)?.depth == content.maxDepth)
            return
        }
        #expect(Bool(false), "no seed reached root")
    }

    @Test func theSysopActsOnItsTurnAndCanTakeAccessAway() throws {
        var harsh = content
        harsh.sysop.intents = [BreachIntent(id: "close", label: "CLOSES", minDepth: 0, removes: ["foothold"])]
        let engine = BreachEngine(content: harsh)
        var state = engine.start(seed: 3, roleID: "root", deck: ["telnet", "ftp-anon", "smb-null", "web-shell"]).0
        let playable = try #require(
            state.hand.indices.first {
                engine.rejection(of: .play(handIndex: $0), in: state) == nil
            })
        state = engine.apply(.play(handIndex: playable), to: state).0
        #expect(state.access.contains("foothold"))
        let (after, events) = engine.apply(.endTurn, to: state)
        #expect(!after.access.contains("foothold"))
        #expect(events.contains { if case .sysopActs = $0 { true } else { false } })
    }

    @Test func everyCardsTextFitsInTenWords() {
        for card in content.cards {
            #expect(engine.rules(card).split(separator: " ").count <= 10, "\(card.id): \(engine.rules(card))")
        }
    }

    @Test func theBundledBreachContentValidates() throws {
        #expect(try BundledContent.load().validateBreach(content).isEmpty)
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
        for seed in UInt64(0)..<100 {
            var state = engine.start(
                seed: seed, roleID: "corporate", deck: ["telnet", "ftp-anon", "smb-null", "web-shell"]
            ).0
            state = engine.apply(.endTurn, to: state).0
            let clock = state.sysopIn
            guard
                let playable = state.hand.indices.first(where: {
                    engine.rejection(of: .play(handIndex: $0), in: state) == nil
                })
            else { continue }
            let (after, events) = engine.apply(.play(handIndex: playable), to: state)
            guard engine.depth(after) > 0, !after.isOver else { continue }
            #expect(after.sysopIn == clock)
            #expect((after.sysopPlan?.minDepth ?? 0) > 0)
            #expect(events.contains { if case .sysopPlans = $0 { true } else { false } })
            return
        }
        #expect(Bool(false), "no seed reached a foothold")
    }
}
