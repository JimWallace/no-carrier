import TestSupport
import Testing

@testable import CarrierCore

/// The region breach's `power` ability: each trigger, target and scale,
/// one test each.
@Suite struct BreachPowerTests {
    let content: BreachContent
    let contest: BreachContest

    init() throws {
        content = try #require(try BundledContent.load().breach)
        contest = try #require(content.regions)
    }

    /// A region breach with `cards` in hand, energy to spare, no rules,
    /// no traits, and nothing on the board.
    func start(_ cards: [String]) -> (BreachEngine, BreachState) {
        let engine = BreachEngine(content: content)
        var state = engine.start(seed: 3, roleID: "corporate", deck: cards, regions: true).0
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

    func ice(_ power: Int, at region: Int, uid: Int, _ state: BreachState) -> BreachState {
        var next = state
        next.board?.regions[region].ice.append(
            BreachUnit(uid: uid, cardID: "firewall", power: power, hidden: false, stolen: false))
        return next
    }

    func play(_ id: String, into region: Int, _ engine: BreachEngine, _ state: BreachState) -> BreachState {
        guard let index = state.hand.firstIndex(where: { $0.cardID == id }) else { return state }
        return engine.apply(.playInto(handIndex: index, region: region), to: state).0
    }

    func programPower(_ id: String, in region: Int, _ state: BreachState) -> Int? {
        state.board?.regions[region].programs.first { $0.cardID == id }?.power
    }

    @Test func onPlayRaisesTheOthersForGood() {
        let (engine, state) = start(["r-tunnel", "r-zombie"])
        let after = play("r-zombie", into: 0, engine, play("r-tunnel", into: 0, engine, state))
        #expect(programPower("r-tunnel", in: 0, after) == 2 + 1)
        #expect(programPower("r-zombie", in: 0, after) == 1)
    }

    @Test func onYourPlayStacksWithEachCardPlayedThere() {
        let (engine, state) = start(["r-pingflood", "r-tunnel", "r-tunnel"])
        var after = play("r-pingflood", into: 0, engine, state)
        after = play("r-tunnel", into: 0, engine, after)
        after = play("r-tunnel", into: 0, engine, after)
        #expect(programPower("r-pingflood", in: 0, after) == 2 + 1 + 1)
    }

    @Test func eachTurnCountsTheSysopCardsAcross() {
        let (engine, state) = start(["r-logicbomb"])
        let board = ice(2, at: 0, uid: 901, ice(2, at: 0, uid: 900, state))
        let after = engine.apply(.endTurn, to: play("r-logicbomb", into: 0, engine, board)).0
        #expect(programPower("r-logicbomb", in: 0, after) == 0 + 2)
    }

    @Test func aPowerCutWearsTheSysopDown() {
        let (engine, state) = start(["r-scrambler"])
        let after = play("r-scrambler", into: 0, engine, ice(4, at: 0, uid: 900, state))
        #expect(after.board?.regions[0].ice.first?.power == 4 - 3)
        #expect(engine.power(of: 0, player: false, in: after) == 1)
    }

    @Test func onSysopPlayAnswersEachSysopCard() {
        let (engine, state) = start(["r-countertrace"])
        var board = play("r-countertrace", into: 0, engine, state)
        board.board?.sysopNext = [BreachSysopPlay(card: CardInstance(uid: 1500, cardID: "firewall"), region: 0)]
        let (after, events) = engine.apply(.endTurn, to: board)
        #expect(programPower("r-countertrace", in: 0, after) == 1 + 2)
        #expect(events.contains { if case .grew(_, "COUNTERTRACE", _, 3) = $0 { true } else { false } })
    }

    @Test func ongoingPowerCountsWhileItStands() {
        let (engine, state) = start(["r-mirror"])
        let board = ice(1, at: 0, uid: 901, ice(1, at: 0, uid: 900, state))
        let after = play("r-mirror", into: 0, engine, board)
        #expect(programPower("r-mirror", in: 0, after) == 1)
        #expect(engine.power(of: 0, player: true, in: after) == 1 + 2 * 2)
    }

    @Test func regionHeldCountsWhenItIsPlayed() {
        let (engine, state) = start(["r-brute", "r-backbone"])
        let after = play("r-backbone", into: 0, engine, play("r-brute", into: 1, engine, state))
        // It holds NETWORK itself, and BRUTE FORCE holds ACCOUNTS.
        #expect(programPower("r-backbone", in: 0, after) == 1 + 2 * 2)
    }

    @Test func echoRunsAnOnPlayPowerTwice() {
        let (engine, state) = start(["r-tunnel", "r-zombie"])
        var board = play("r-tunnel", into: 0, engine, state)
        let programs = board.board?.regions[0].programs ?? []
        board.board?.regions[0] = BreachRegionState(
            name: "NETWORK", ruleID: "disk-cache", revealed: true, programs: programs, ice: [], trapped: false)
        let after = play("r-zombie", into: 0, engine, board)
        #expect(programPower("r-tunnel", in: 0, after) == 2 + 1 + 1)
    }

    @Test func aHiddenCardsPowerChangeShowsNoEvent() {
        let (engine, state) = start(["r-ghost", "r-zombie"])
        let board = play("r-ghost", into: 0, engine, state)
        let index = board.hand.firstIndex { $0.cardID == "r-zombie" } ?? 0
        let (after, events) = engine.apply(.playInto(handIndex: index, region: 0), to: board)
        #expect(programPower("r-ghost", in: 0, after) == 4 + 1)
        #expect(!events.contains { if case .grew(_, "GHOST", _, _) = $0 { true } else { false } })
    }

    @Test func thePreviewCountsTheRegionTheCardWillHold() {
        let (engine, state) = start(["r-brute", "r-backbone"])
        let board = play("r-brute", into: 1, engine, state)
        let index = board.hand.firstIndex { $0.cardID == "r-backbone" } ?? 0
        #expect(engine.preview(index, into: 0, in: board).contains("+4"))
    }

    @Test func aPowerAbilityReadsAsItsParts() throws {
        let engine = BreachEngine(content: content)
        let card = try #require(content.card("r-logicbomb"))
        #expect(engine.regionRules(card) == "EACH TURN: +1 POWER PER SYSOP CARD HERE.")
    }

    @Test func thePreviewShowsAnOnPlayPower() {
        let (engine, state) = start(["r-tunnel", "r-zombie"])
        let board = play("r-tunnel", into: 0, engine, state)
        #expect(engine.preview(0, into: 0, in: board).contains("OTHERS +1"))
    }

    @Test(arguments: [
        BreachAbility(op: .power, amount: 1, trigger: nil, target: .itself),
        BreachAbility(op: .power, amount: -1, trigger: .ongoing, target: .sysop),
        BreachAbility(op: .power, amount: 1, trigger: .ongoing, target: .itself, scale: .regionHeld),
        BreachAbility(op: .power, amount: 2, trigger: .onPlay, target: .sysop),
        BreachAbility(op: .power, amount: -1, trigger: .ongoing, target: .others),
        BreachAbility(op: .boost, amount: 1, trigger: .onPlay),
    ])
    func aPowerAbilityThatCannotWorkDoesNotValidate(_ ability: BreachAbility) throws {
        var broken = content
        let index = try #require(broken.cards.firstIndex { $0.id == "r-zombie" })
        broken.cards[index].ability = ability
        let pack = try BundledContent.load()
        #expect(!pack.validateBreachContest(broken).isEmpty)
    }
}
