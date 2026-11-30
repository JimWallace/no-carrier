import TestSupport
import Testing

@testable import CarrierCore

/// The region breach's rules (addendum 05), one test each.
@Suite struct BreachContestTests {
    let content: BreachContent
    let contest: BreachContest

    init() throws {
        content = try #require(try BundledContent.load().breach)
        contest = try #require(content.regions)
    }

    /// A region breach with `cards` in hand, energy to spare, no rules in
    /// force and nothing on the board.
    func start(_ cards: [String], seed: UInt64 = 3, role: String = "corporate") -> (BreachEngine, BreachState) {
        let engine = BreachEngine(content: content)
        var state = engine.start(seed: seed, roleID: role, deck: cards, regions: true).0
        state.hand = cards.enumerated().map { CardInstance(uid: $0.offset, cardID: $0.element) }
        state.drawPile = []
        state.energy = 30
        for index in state.board?.regions.indices ?? 0..<0 {
            state.board?.regions[index].revealed = false
        }
        state.board?.sysopNext = []
        state.board?.traits = []
        return (engine, state)
    }

    func withTrait(_ id: String, _ state: BreachState) -> BreachState {
        var next = state
        next.board?.traits = [id]
        return next
    }

    func withRule(_ id: String, at region: Int, _ state: BreachState) -> BreachState {
        var next = state
        guard let board = next.board else { return next }
        var regions = board.regions
        let old = regions[region]
        regions[region] = BreachRegionState(
            name: old.name, ruleID: id, revealed: true, programs: old.programs, ice: old.ice, trapped: old.trapped)
        next.board?.regions = regions
        return next
    }

    func ice(_ power: Int, at region: Int, uid: Int = 900, _ state: BreachState) -> BreachState {
        var next = state
        next.board?.regions[region].ice.append(
            BreachUnit(uid: uid, cardID: "firewall", power: power, hidden: false, stolen: false))
        return next
    }

    @Test func aRegionBreachHasABoardAndAChainBreachDoesNot() {
        let engine = BreachEngine(content: content)
        let regions = engine.start(seed: 3, roleID: "kiosk", regions: true).0
        #expect(regions.board?.regions.map(\.name) == contest.regions)
        #expect(engine.start(seed: 3, roleID: "kiosk").0.board == nil)
    }

    @Test func aProgramNeedsARegion() {
        let (engine, state) = start(["r-brute"])
        #expect(engine.apply(.play(handIndex: 0), to: state).1 == [.rejected(.needsRegion)])
        let after = engine.apply(.playInto(handIndex: 0, region: 1), to: state).0
        #expect(engine.power(of: 1, player: true, in: after) == 3)
    }

    @Test func theSysopHoldsATie() {
        let (engine, state) = start(["r-brute"])
        let played = engine.apply(.playInto(handIndex: 0, region: 0), to: ice(3, at: 0, state)).0
        #expect(!engine.holds(0, in: played))
        #expect(engine.holds(0, in: ice(2, at: 0, start(["r-brute"]).1).placing("r-brute", 0, engine)))
    }

    @Test func aRuleAppliesOnlyOnceRevealed() {
        let (engine, state) = start(["r-brute"])
        var hidden = withRule("open-port", at: 0, state)
        hidden.board?.regions[0].revealed = false
        #expect(engine.power(of: 0, player: true, in: hidden.placing("r-brute", 0, engine)) == 3)
        #expect(
            engine.power(of: 0, player: true, in: withRule("open-port", at: 0, state).placing("r-brute", 0, engine))
                == 5)
    }

    @Test func anAirGapRefusesLoudCards() {
        let (engine, state) = start(["r-brute", "r-tunnel"])
        let gapped = withRule("air-gap", at: 0, state)
        #expect(engine.apply(.playInto(handIndex: 0, region: 0), to: gapped).1 == [.rejected(.tooLoud)])
        #expect(engine.rejection(of: .playInto(handIndex: 1, region: 0), in: gapped) == nil)
    }

    @Test func aSlowModemCapsPrograms() {
        let (engine, state) = start(["r-tunnel", "r-tunnel", "r-tunnel"])
        var capped = withRule("slow-modem", at: 0, state)
        capped = engine.apply(.playInto(handIndex: 0, region: 0), to: capped).0
        capped = engine.apply(.playInto(handIndex: 0, region: 0), to: capped).0
        #expect(engine.apply(.playInto(handIndex: 0, region: 0), to: capped).1 == [.rejected(.regionFull)])
    }

    @Test func aDiskCacheRunsOnPlayTwice() {
        let (engine, state) = start(["r-kill"])
        let board = ice(3, at: 0, uid: 901, ice(3, at: 0, withRule("disk-cache", at: 0, state)))
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: board).0
        #expect(after.board?.regions[0].ice.isEmpty == true)
    }

    @Test func killDeletesTheWeakestICE() {
        let (engine, state) = start(["r-kill"])
        let board = ice(6, at: 0, uid: 901, ice(3, at: 0, state))
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: board).0
        #expect(after.board?.regions[0].ice.map(\.power) == [6])
    }

    @Test func phishStealsSmallICE() {
        let (engine, state) = start(["r-phish"])
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: ice(3, at: 0, state)).0
        #expect(engine.power(of: 0, player: false, in: after) == 0)
        #expect(engine.power(of: 0, player: true, in: after) == 3)
    }

    @Test func aKeyloggerBoostsTheOthers() {
        let (engine, state) = start(["r-keylogger", "r-brute"])
        let after = state.placing("r-keylogger", 0, engine).placing("r-brute", 0, engine)
        #expect(engine.power(of: 0, player: true, in: after) == 2 + 3 + 1)
    }

    @Test func aWormGrowsEachTurn() {
        let (engine, state) = start(["r-worm"])
        let after = engine.apply(.endTurn, to: state.placing("r-worm", 0, engine)).0
        #expect(after.board?.regions[0].programs.first?.power == 1)
    }

    @Test func aGhostIsHiddenFromTheSysop() {
        let (engine, state) = start(["r-ghost"])
        let after = state.placing("r-ghost", 0, engine)
        #expect(engine.power(of: 0, player: true, in: after) == 4)
        #expect(engine.power(of: 0, player: true, in: after, seenBySysop: true) == 0)
    }

    @Test func zeroDayCountsEveryOtherCard() {
        let (engine, state) = start(["r-tunnel", "r-zero-day"])
        let after = ice(3, at: 0, state).placing("r-tunnel", 0, engine).placing("r-zero-day", 0, engine)
        #expect(engine.power(of: 0, player: true, in: after) == 2 + 0 + 2 * 2)
    }

    @Test func theSysopPlaysWhatItShowed() throws {
        let engine = BreachEngine(content: content)
        let state = engine.start(seed: 5, roleID: "corporate", regions: true).0
        let shown = try #require(state.board?.sysopNext)
        let events = engine.apply(.endTurn, to: state).1
        // A sysop card with power tells its story as `iceUp`; the rest as `sysopPlays`.
        let played = events.compactMap { event -> String? in
            switch event {
            case .sysopPlays(let card, _), .iceUp(_, let card, _, _): card
            default: nil
            }
        }
        #expect(played == shown.compactMap { contest.sysopCard($0.card.cardID)?.name })
    }

    @Test func killSessionCannotTouchARootkitRegion() {
        let (engine, state) = start(["r-rootkit", "r-exploit"])
        var board = state.placing("r-rootkit", 0, engine).placing("r-exploit", 0, engine)
        board.board?.sysopNext = [BreachSysopPlay(card: CardInstance(uid: 1500, cardID: "kill-session"), region: 0)]
        let after = engine.apply(.endTurn, to: board).0
        #expect(after.board?.regions[0].programs.count == 2)
    }

    @Test func aHoneypotDeletesTheNextProgram() {
        let (engine, state) = start(["r-brute"])
        var trapped = state
        trapped.board?.regions[0].trapped = true
        let (after, events) = engine.apply(.playInto(handIndex: 0, region: 0), to: trapped)
        #expect(events.contains(.trapSprung(card: "BRUTE FORCE", region: "NETWORK")))
        #expect(after.board?.regions[0].programs.isEmpty == true)
    }

    @Test func theWindowClosingGivesRootForTwoRegions() {
        let (engine, state) = start(["r-brute", "r-brute"])
        var last = state.placing("r-brute", 0, engine).placing("r-brute", 1, engine)
        last.turn = contest.window
        last.board?.sysopNext = []
        #expect(engine.apply(.endTurn, to: last).0.outcome == .rooted)
        var one = state.placing("r-brute", 0, engine)
        one.turn = contest.window
        one.board?.sysopNext = []
        #expect(engine.apply(.endTurn, to: one).0.outcome == .timeUp(held: 1))
    }

    @Test func theSysopRigStartsHidden() throws {
        let engine = BreachEngine(content: content)
        let state = engine.start(seed: 3, roleID: "corporate", regions: true).0
        let board = try #require(state.board)
        #expect(board.traits.count == contest.sysopRig("corporate")?.traits)
        // Only LAZY ADMIN shows on turn 1: it fires by sleeping.
        #expect(board.knownTraits.allSatisfy { $0 == "lazy-admin" })
        // Every part of its machine starts unknown.
        #expect(engine.sysopSpecs(state).allSatisfy { $0.value == nil })
        let hidden = engine.sysopTraitLines(state).filter { $0.text == nil }.count
        #expect(hidden == board.traits.count - board.knownTraits.count)
    }

    @Test func holdingARegionGivesItsIntelWhenTheTurnEnds() throws {
        let (engine, state) = start(["r-exploit"])
        let traced = withTrait("auto-patch", state)
        let played = engine.apply(.playInto(handIndex: 0, region: 1), to: traced).0
        #expect(played.board?.knownSpecs.isEmpty == true)
        let (after, events) = engine.apply(.endTurn, to: played)
        #expect(after.board?.knownSpecs.contains(.hand) == true)
        #expect(after.board?.knownTraits == ["auto-patch"])
        #expect(events.contains { if case .traitFound(_, _, "FROM ACCOUNTS") = $0 { true } else { false } })
    }

    @Test func fingerprintRevealsATrait() {
        let (engine, state) = start(["r-fingerprint"])
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: withTrait("ids", state)).0
        #expect(after.board?.knownTraits == ["ids"])
    }

    @Test func fingerprintDrawsWhenNothingIsHidden() {
        var (engine, state) = start(["r-fingerprint"])
        state.drawPile = [CardInstance(uid: 50, cardID: "r-brute")]
        let (after, events) = engine.apply(.playInto(handIndex: 0, region: 0), to: state)
        #expect(after.hand.map(\.cardID) == ["r-brute"])
        #expect(events.contains(.drew(cards: ["BRUTE FORCE"])))
    }

    @Test func jackingOutKeepsWhatWasHeldWhenTheTurnBegan() {
        let (engine, state) = start(["r-brute", "r-brute"])
        let late = state.placing("r-brute", 0, engine).placing("r-brute", 1, engine)
        #expect(engine.heldRegions(late).count == 2)
        let after = engine.apply(.jackOut, to: late).0
        #expect(after.outcome == .jackedOut(depth: 0))
    }

    @Test func phishDoesNotOverfillASlowModem() {
        let (engine, state) = start(["r-tunnel", "r-phish"])
        let capped = ice(2, at: 0, withRule("slow-modem", at: 0, state)).placing("r-tunnel", 0, engine)
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: capped).0
        #expect(after.board?.regions[0].programs.count == 2)
        #expect(after.board?.regions[0].ice.count == 1)
    }

    @Test func thePreviewNamesWhatAnOnPlayCardHits() {
        let (engine, state) = start(["r-kill", "r-phish"])
        let board = ice(3, at: 0, state)
        #expect(engine.preview(0, into: 0, in: board).contains("DELETES FIREWALL 3"))
        #expect(engine.preview(1, into: 0, in: board).contains("STEALS FIREWALL 3"))
        #expect(engine.preview(0, into: 1, in: board).contains("NOTHING TO DELETE"))
    }

    @Test func thePreviewShowsAKnownTraitOnly() {
        let (engine, state) = start(["r-brute"])
        var watched = withTrait("ids", state)
        #expect(!engine.preview(0, into: 0, in: watched).contains("TRIPWIRE"))
        watched.board?.knownTraits = ["ids"]
        #expect(engine.preview(0, into: 0, in: watched).contains("TRIPWIRE: SYSOP +1 HERE"))
    }

    @Test func theSysopHandShowsOnceItsCacheIsKnown() {
        let (engine, state) = start([])
        var known = state
        known.board?.sysopHand = [CardInstance(uid: 1600, cardID: "firewall")]
        #expect(engine.sysopHand(known) == nil)
        known.board?.knownSpecs = [.hand]
        #expect(engine.sysopHand(known) == ["FIREWALL 3"])
    }

    @Test func theSysopBreaksTiesInTheTurnsDrawnOrder() throws {
        let (engine, state) = start([])
        var tied = state
        tied.board?.sysopHand = [CardInstance(uid: 1600, cardID: "firewall")]
        tied.board?.sysopEnergy = 1
        tied.board?.regionOrder = [2, 0, 1]
        #expect(engine.sysopPlan(tied).first?.region == 2)
        tied.board?.regionOrder = [1, 2, 0]
        #expect(engine.sysopPlan(tied).first?.region == 1)
    }

    @Test func eachTurnRecordsWhatIsHeldAndTheSysopsOrder() {
        let (engine, state) = start(["r-brute"])
        let next = engine.apply(.endTurn, to: state.placing("r-brute", 0, engine)).0
        #expect(next.board?.heldAtStart == engine.heldRegions(next).count)
        #expect(next.board?.regionOrder.sorted() == [0, 1, 2])
        #expect(engine.depth(next) == next.board?.heldAtStart)
        let again = engine.apply(.endTurn, to: state.placing("r-brute", 0, engine)).0
        #expect(again.board?.regionOrder == next.board?.regionOrder)
    }

    @Test func theSysopSetsNoHoneypotOnTheLastTurn() {
        let (engine, state) = start([])
        var late = state
        late.board?.sysopHand = [CardInstance(uid: 1600, cardID: "honeypot")]
        late.board?.sysopEnergy = 1
        #expect(engine.sysopPlan(late).count == 1)
        late.turn = contest.window
        #expect(engine.sysopPlan(late).isEmpty)
    }

    @Test func theSysopTakesARegionBackBeforeGuardingAnEmptyOne() {
        let (engine, state) = start(["r-brute"])
        var board = state.placing("r-brute", 2, engine)
        board.board?.sysopHand = [CardInstance(uid: 1600, cardID: "firewall")]
        board.board?.sysopEnergy = 1
        board.board?.regionOrder = [0, 1, 2]
        #expect(engine.sysopPlan(board).first?.region == 2)
    }

    @Test func downloadDrawsACard() {
        var (engine, state) = start(["r-download"])
        state.drawPile = [CardInstance(uid: 50, cardID: "r-brute")]
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: state).0
        #expect(after.hand.map(\.cardID) == ["r-brute"])
    }

    @Test func overclockGivesEnergyNextTurn() {
        let (engine, state) = start(["r-overclock"])
        let (played, events) = engine.apply(.playInto(handIndex: 0, region: 0), to: state)
        #expect(events.contains(.energyBanked(amount: 2)))
        let next = engine.apply(.endTurn, to: played).0
        let usual = engine.apply(.endTurn, to: state).0
        #expect(next.energy == usual.energy + 2)
        #expect(engine.apply(.endTurn, to: next).0.energy == usual.energy + 1)
    }

    @Test func aHomeCardIsStrongerInItsRegion() {
        let (engine, state) = start(["r-social", "r-social"])
        let home = state.placing("r-social", 1, engine)
        let away = state.placing("r-social", 0, engine)
        #expect(engine.power(of: 1, player: true, in: home) == 1 + 3)
        #expect(engine.power(of: 0, player: true, in: away) == 1)
    }

    @Test func logWipeLowersTheAlarm() {
        var (engine, state) = start(["r-logwipe"])
        state.alarm = 40
        let (after, events) = engine.apply(.playInto(handIndex: 0, region: 0), to: state)
        #expect(after.alarm == 25)
        #expect(events.contains(.alarmScrubbed(amount: 15)))
    }

    @Test func aDrawAbilityWithoutAnAmountDoesNotValidate() throws {
        var broken = content
        let index = try #require(broken.cards.firstIndex { $0.id == "r-download" })
        broken.cards[index].ability?.amount = nil
        let pack = try BundledContent.load()
        #expect(!pack.validateBreachContest(broken).isEmpty)
    }

    @Test func theRewardPoolHoldsNoStarterCard() {
        #expect(Set(contest.pool).isDisjoint(with: contest.starterDeck))
    }

    @Test func overclockedEnergyShowsAboveTheCap() {
        var (engine, state) = start([])
        state.energy = contest.maxEnergy + 2
        let cpu = engine.rigSpecs(for: state).first { $0.effect.hasPrefix("ENERGY") }
        #expect(cpu?.effect == "ENERGY \(contest.maxEnergy + 2) (\(contest.maxEnergy) +2)")
    }

    @Test func aHomeCardNamingAnUnknownRegionDoesNotValidate() throws {
        var broken = content
        let index = try #require(broken.cards.firstIndex { $0.id == "r-social" })
        broken.cards[index].ability?.region = "LOBBY"
        let pack = try BundledContent.load()
        #expect(!pack.validateBreachContest(broken).isEmpty)
    }

    @Test func bothRigsListTheirHardware() {
        let (engine, state) = start(["r-sniffer"])
        let mine = engine.rigSpecs(for: state)
        #expect(mine.map(\.label) == content.rig.parts.map(\.slot))
        #expect(mine.first?.effect.hasPrefix("ENERGY") == true)
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: state).0
        let theirs = engine.sysopSpecs(after)
        #expect(theirs.allSatisfy { $0.value != nil })
        #expect(theirs.contains { $0.effect.hasPrefix("DECK") })
    }

    @Test func snifferRevealsTheRig() {
        let (engine, state) = start(["r-sniffer"])
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: state).0
        #expect(after.board?.knownSpecs.count == 3)
    }

    @Test func idsRaisesICEWhereALoudCardLands() {
        let (engine, state) = start(["r-brute", "r-tunnel"])
        let watched = withTrait("ids", state)
        let loud = engine.apply(.playInto(handIndex: 0, region: 0), to: watched)
        #expect(engine.power(of: 0, player: false, in: loud.0) == 1)
        #expect(loud.1.contains { if case .traitFound("TRIPWIRE", _, "IT FIRED") = $0 { true } else { false } })
        let quiet = engine.apply(.playInto(handIndex: 1, region: 1), to: watched).0
        #expect(engine.power(of: 1, player: false, in: quiet) == 0)
    }

    @Test func backupTapesGuardTheFirstRegionHeldOnce() {
        let (engine, state) = start(["r-exploit"])
        let held = withTrait("backup-tapes", state).placing("r-exploit", 0, engine)
        let after = engine.apply(.endTurn, to: held).0
        #expect(engine.power(of: 0, player: false, in: after) == 4)
        #expect(after.board?.backupUsed == true)
    }

    @Test func autoPatchDeletesTheWeakestInItsRegion() {
        let (engine, state) = start(["r-tunnel"])
        var patched = withTrait("auto-patch", state).placing("r-tunnel", 2, engine)
        patched.turn = 2
        let after = engine.apply(.endTurn, to: patched).0
        #expect(after.board?.regions[2].programs.isEmpty == true)
    }

    @Test func aLazyAdminSleepsThroughTurnOne() throws {
        let engine = BreachEngine(content: content)
        for seed in 1...200 as ClosedRange<UInt64> {
            let state = engine.start(seed: seed, roleID: "kiosk", regions: true).0
            guard state.board?.traits.contains("lazy-admin") == true else { continue }
            #expect(state.board?.sysopNext.isEmpty == true)
            #expect(state.board?.knownTraits.contains("lazy-admin") == true)
            return
        }
        #expect(Bool(false), "no kiosk in 200 seeds drew LAZY ADMIN")
    }

    @Test func aSecondAdminAddsEnergyOnItsTurn() {
        let (engine, state) = start(["r-tunnel"])
        var late = withTrait("second-admin", state)
        late.turn = 3
        let after = engine.apply(.endTurn, to: late).0
        let rig = contest.sysopRig("corporate")
        let base = min((rig?.startEnergy ?? 0) + 3, rig?.maxEnergy ?? 0)
        #expect(after.board?.sysopEnergy == base + 2)
    }

    @Test func theSameSeedDrawsTheSameTraits() {
        let engine = BreachEngine(content: content)
        let first = engine.start(seed: 21, roleID: "root", regions: true).0
        let second = engine.start(seed: 21, roleID: "root", regions: true).0
        #expect(first.board?.traits == second.board?.traits)
        #expect(first.board?.traits.count == contest.sysopRig("root")?.traits)
    }

    @Test func aTraitMissingItsNumbersDoesNotValidate() throws {
        var broken = content
        broken.regions?.sysopTraits[0].amount = nil
        let pack = try BundledContent.load()
        #expect(!pack.validateBreachContest(broken).isEmpty)
    }

    @Test func aRegionHoldsAtMostItsSlotsPerSide() {
        let cards = Array(repeating: "r-tunnel", count: contest.slots + 1)
        var (engine, state) = start(cards)
        for _ in 0..<contest.slots { state = state.placing("r-tunnel", 0, engine) }
        #expect(engine.apply(.playInto(handIndex: 0, region: 0), to: state).1 == [.rejected(.regionFull)])
        var full = state
        full.board?.sysopNext = [BreachSysopPlay(card: CardInstance(uid: 1500, cardID: "firewall"), region: 0)]
        for slot in 0..<contest.slots { full = ice(1, at: 0, uid: 900 + slot, full) }
        let after = engine.apply(.endTurn, to: full).0
        #expect(after.board?.regions[0].ice.count == contest.slots)
    }

    @Test func aKioskHasNoAlarm() {
        let (engine, state) = start(["r-brute"], role: "kiosk")
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: state).0
        #expect(!engine.alarmCounts(after))
        #expect(after.alarm == 0)
    }

    @Test func aCorporateHostCountsNoise() {
        let (engine, state) = start(["r-brute"], role: "corporate")
        let after = engine.apply(.playInto(handIndex: 0, region: 0), to: state).0
        #expect(after.alarm > 0)
    }

    @Test(arguments: 1...40 as ClosedRange<UInt64>)
    func aKioskDealsNoNoiseRules(seed: UInt64) {
        let engine = BreachEngine(content: content)
        let state = engine.start(seed: seed, roleID: "kiosk", regions: true).0
        let ops = (state.board?.regions ?? []).compactMap { $0.ruleID.flatMap { contest.rule($0)?.op } }
        #expect(!ops.contains(.loud))
        #expect(!ops.contains(.quiet))
    }

    @Test func theSameSeedGivesTheSameFight() {
        let engine = BreachEngine(content: content)
        var first = engine.start(seed: 11, roleID: "corporate", regions: true).0
        var second = engine.start(seed: 11, roleID: "corporate", regions: true).0
        for _ in 0..<3 {
            first = engine.apply(.endTurn, to: first).0
            second = engine.apply(.endTurn, to: second).0
        }
        #expect(first == second)
    }
}

extension BreachState {
    /// Plays the first `cardID` in hand into `region`.
    func placing(_ cardID: String, _ region: Int, _ engine: BreachEngine) -> BreachState {
        guard let index = hand.firstIndex(where: { $0.cardID == cardID }) else { return self }
        return engine.apply(.playInto(handIndex: index, region: region), to: self).0
    }
}
