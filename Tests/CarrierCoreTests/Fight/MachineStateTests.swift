import CarrierCore
import TestSupport
import Testing

/// The three experiment flags that give cards something on the machine to
/// change (decisions.md, "Making card impact visible"): `machineStatus`,
/// `accounts` and `services`. Each has a test with it on and one with it
/// off.
@Suite struct MachineStateTests {
    let content: ContentPack
    let engine: Engine

    init() throws {
        content = try BundledContent.load()
        engine = Engine(content: content)
    }

    /// A LINNET machine with two users, so the terminal words and the
    /// accounts exist.
    func linnet(_ hand: [String], flags: [MechanicFlag] = []) -> FightFixture {
        var fixture = FightFixture()
        fixture.osFamilyID = "linnet"
        fixture.users = ["alice", "bob"]
        fixture.hand = hand
        fixture.cycles = 10
        fixture.flags = flags
        return fixture
    }

    func play(_ indices: [Int], from state: GameState) -> (GameState, [Event]) {
        var state = state
        var events: [Event] = []
        for index in indices {
            let (next, more) = engine.apply(.play(handIndex: index), to: state)
            state = next
            events += more
        }
        return (state, events)
    }

    // MARK: - machineStatus

    @Test func coreDumpBoostsTheNextExploitOnly() {
        let start = linnet(["overflow", "brute", "brute"], flags: [.machineStatus]).state(content: content)
        let (afterOverflow, set) = play([0], from: start)
        #expect(set.contains(.statusSet(name: "CORE DUMP")))
        #expect(afterOverflow.fight.statuses.map(\.name) == ["CORE DUMP"])
        let (afterBrute, used) = play([0], from: afterOverflow)
        #expect(afterBrute.layerHP == [20 - 5 - 9, 20])
        #expect(used.contains(.statusExpired(name: "CORE DUMP")))
        #expect(afterBrute.fight.statuses.isEmpty)
        let (afterSecond, _) = play([0], from: afterBrute)
        #expect(afterSecond.layerHP == [0, 20])
    }

    @Test func aStatusSetAgainReplacesTheOneItUsed() {
        let start = linnet(["overflow", "overflow"], flags: [.machineStatus]).state(content: content)
        let (state, _) = play([0, 0], from: start)
        #expect(state.layerHP == [20 - 5 - 8, 20])
        #expect(state.fight.statuses.map(\.name) == ["CORE DUMP"])
    }

    @Test func aTurnStatusLastsUntilTheNextTurn() {
        let start = linnet(["forkbomb"], flags: [.machineStatus]).state(content: content)
        let (state, _) = play([0], from: start)
        #expect(state.fight.statuses.map(\.name) == ["LOAD 99%"])
        let (next, events) = engine.apply(.endTurn, to: state)
        #expect(events.contains(.statusExpired(name: "LOAD 99%")))
        #expect(next.fight.statuses.isEmpty)
    }

    @Test func withoutTheFlagNoStatusIsSet() {
        let start = linnet(["overflow", "brute"]).state(content: content)
        let (state, events) = play([0, 0], from: start)
        #expect(state.layerHP == [20 - 5 - 6, 20])
        #expect(state.fight.statuses.isEmpty)
        #expect(!events.contains(.statusSet(name: "CORE DUMP")))
    }

    // MARK: - accounts

    @Test func phishTakesAnAccountThatHelpsAgainstAuth() {
        var fixture = linnet(["phish", "brute"], flags: [.accounts])
        fixture.layers = [SecurityLayer(kind: .auth, hp: 30)]
        let (state, events) = play([0, 0], from: fixture.state(content: content))
        #expect(events.contains(.accountTaken(user: "alice")))
        #expect(state.fight.accounts == ["alice"])
        // PHISH hits before it takes the account; BRUTE gets the bonus.
        #expect(state.layerHP == [30 - 7 - (6 + content.tuning.accounts.authBonus)])
    }

    @Test func accountsRunOut() {
        var fixture = linnet(["phish", "phish", "phish"], flags: [.accounts])
        fixture.layers = [SecurityLayer(kind: .auth, hp: 50)]
        let (state, _) = play([0, 0, 0], from: fixture.state(content: content))
        #expect(state.fight.accounts == ["alice", "bob"])
    }

    @Test func withoutTheFlagNoAccountIsTaken() {
        var fixture = linnet(["phish", "brute"])
        fixture.layers = [SecurityLayer(kind: .auth, hp: 30)]
        let (state, events) = play([0, 0], from: fixture.state(content: content))
        #expect(state.fight.accounts.isEmpty)
        #expect(!events.contains(.accountTaken(user: "alice")))
        #expect(state.layerHP == [30 - 7 - 6])
    }

    // MARK: - services

    @Test func aPortCardWaitsForAnOpenPort() {
        let start = linnet(["overflow", "brute", "brute"], flags: [.services]).state(content: content)
        let (refused, events) = engine.apply(.play(handIndex: 0), to: start)
        #expect(refused == start)
        #expect(events == [.actionRejected(reason: .noOpenPort(cardID: "overflow"))])
        // Two BRUTEs take 12 of 20: one of LINNET's three ports opens.
        let (opened, played) = play([1, 1], from: start)
        #expect(opened.fight.openServices(content: content) == ["79 FINGER"])
        #expect(played.contains(.portOpened(service: "79 FINGER")))
        #expect(engine.rejection(forPlaying: 0, in: opened.fight, rules: opened.rules) == nil)
    }

    @Test func hardenClosesAPortWithAnEvent() {
        var fixture = linnet([], flags: [.services])
        fixture.layers = [SecurityLayer(kind: .firewall, hp: 20), SecurityLayer(kind: .auth, hp: 20)]
        fixture.ice = ["gatekeeper"]
        var state = fixture.state(content: content)
        // 8 of 20 down: one port open. GATEKEEPER opens with HARDEN 5.
        state.fight.machine.layers[0].hp = 12
        let (_, events) = engine.apply(.endTurn, to: state)
        #expect(events.contains(.layerHardened(layer: .firewall, amount: 5, hp: 17)))
        #expect(events.contains(.portClosed(service: "79 FINGER")))
    }

    @Test func withoutTheFlagAPortCardRunsAtOnceAndNoPortEventFires() {
        let start = linnet(["overflow", "brute", "brute"]).state(content: content)
        #expect(engine.rejection(forPlaying: 0, in: start.fight, rules: start.rules) == nil)
        let (_, events) = play([1, 1], from: start)
        #expect(!events.contains(.portOpened(service: "79 FINGER")))
    }

    @Test func aMachineWithNoServicesHasNoPortToWaitFor() {
        var fixture = FightFixture()
        fixture.hand = ["overflow"]
        fixture.flags = [.services]
        let start = fixture.state(content: content)
        #expect(engine.rejection(forPlaying: 0, in: start.fight, rules: start.rules) == nil)
    }

    // MARK: - What the terminal shows

    @Test func theLayersSayWhatTheirHPStandsFor() {
        var fixture = linnet([])
        fixture.layers = [
            SecurityLayer(kind: .firewall, hp: 20), SecurityLayer(kind: .auth, hp: 20),
            SecurityLayer(kind: .kernel, hp: 10),
        ]
        var fight = fixture.state(content: content).fight
        let flags = FlagSet()
        func readout(_ kind: LayerKind) -> String? { fight.readout(of: kind, content: content, flags: flags) }
        #expect(readout(.firewall) == "FILTERED")
        #expect(readout(.auth) == "LOGIN:")
        #expect(readout(.kernel) == "KERNEL LOCKED")
        fight.machine.layers[0].hp = 8
        #expect(readout(.firewall) == "OPEN 79")
        fight.machine.layers[0].hp = 0
        fight.machine.layers[1].hp = 9
        #expect(readout(.firewall) == "DOWN")
        #expect(readout(.auth) == "USER alice")
        fight.machine.layers[1].hp = 0
        fight.machine.layers[2].hp = 4
        #expect(readout(.auth) == "ROOT")
        #expect(readout(.kernel) == "MODULE LOADED")
    }

    @Test func withAccountsTheAuthLineShowsTheAccountsTaken() {
        var fixture = linnet([], flags: [.accounts])
        fixture.layers = [SecurityLayer(kind: .auth, hp: 4)]
        var state = fixture.state(content: content)
        #expect(state.fight.readout(of: .auth, content: content, flags: state.rules.flags) == "LOGIN:")
        state.fight.accounts = ["bob"]
        #expect(state.fight.readout(of: .auth, content: content, flags: state.rules.flags) == "USER bob")
    }

    @Test func filesComeIntoViewLayerByLayer() {
        var fixture = linnet([])
        fixture.filesystem =
            ["/etc/passwd", "/etc/inetd.conf", "/var/log/messages", "/var/spool/mail/", "/tmp/core"]
            + ["/home/alice/", "/home/bob/", "/srv/org/", "/srv/org/plans.txt"]
        var fight = fixture.state(content: content).fight
        let flags = FlagSet()
        #expect(fight.visibleFiles(content: content, flags: flags).isEmpty)
        fight.machine.layers[0].hp = 0
        fight.machine.layers[1].hp = 10
        #expect(
            fight.visibleFiles(content: content, flags: flags) == Array(fixture.filesystem.prefix(5)) + ["/home/alice/"]
        )
        fight.machine.layers[1].hp = 0
        #expect(fight.visibleFiles(content: content, flags: flags) == fixture.filesystem)
    }

    @Test func narrationNamesWhatChanged() throws {
        let start = linnet(["brute", "brute"]).state(content: content)
        let (after, _) = play([0, 0], from: start)
        let lines = FightNarration.changes(
            from: start.fight, to: after.fight, content: content, flags: start.rules.flags)
        #expect(lines == ["PORT 79 FINGER OPEN"])
        let phish = try #require(content.card("phish"))
        #expect(
            FightNarration.flavor(of: phish, in: start.fight, flags: start.rules.flags)
                == "MAIL TO alice: PAYROLL UPDATE")
    }

    @Test func thePreviewIsWhatThePlayWouldDo() {
        var fixture = linnet(["brute", "proxy", "payload"])
        fixture.layers = [SecurityLayer(kind: .firewall, hp: 4), SecurityLayer(kind: .auth, hp: 20)]
        let state = fixture.state(content: content)
        #expect(engine.preview(playing: 0, in: state)?.label == "FW 4>0 AUTH 20>18")
        #expect(engine.preview(playing: 1, in: state)?.label == nil)
        #expect(engine.preview(playing: 2, in: state) == nil)
    }

    @Test func thePreviewHidesTheWeaknessUntilProbe() {
        var fixture = linnet(["brute"])
        fixture.weak = [.privesc]
        fixture.resist = [.overflow]
        fixture.hand = ["sudo", "overflow"]
        var state = fixture.state(content: content)
        // SUDO is privesc: 4 dmg, x1.5 once the weakness is known.
        #expect(engine.preview(playing: 0, in: state)?.label == "FW 20>16")
        #expect(engine.preview(playing: 1, in: state)?.label == "FW 20>15")
        state.fight.revealed = true
        #expect(engine.preview(playing: 0, in: state)?.label == "FW 20>14")
        #expect(engine.preview(playing: 1, in: state)?.label == "FW 20>18")
    }

    @Test func aCardShowsOnlyTheMechanicsThatAreOn() throws {
        let overflow = try #require(content.card("overflow"))
        let off = overflow.under(FlagSet())
        #expect(off.headline == "ATK 5")
        #expect(!off.needsOpenPort)
        var on = FlagSet()
        on[.machineStatus] = true
        on[.services] = true
        #expect(overflow.under(on).headline == "ATK 5 CORE DUMP")
        #expect(overflow.under(on).abilities.contains { $0.short == "PORT" })
    }

    @Test func everyReadoutFitsBesideItsBar() {
        // The fight screen leaves 13 columns after the bar (FightScreen).
        for family in content.osFamilies {
            let terminal = family.terminal
            #expect(terminal != nil, "\(family.id) has no terminal words")
            let words = [terminal?.login, terminal?.superuser].compactMap(\.self) + (terminal?.kernel ?? [])
            for word in words { #expect(word.count <= 13, "\(family.id): \(word)") }
            let twoPorts = (terminal?.services ?? []).prefix(2).map(OSTerminal.port(of:)).joined(separator: ",")
            #expect("OPEN \(twoPorts)".count <= 13, "\(family.id): \(twoPorts)")
        }
    }
}
