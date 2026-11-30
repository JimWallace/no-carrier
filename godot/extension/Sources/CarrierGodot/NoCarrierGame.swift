import CarrierContent
import CarrierCore
import CarrierGen
import CarrierMusic
import Foundation
import SwiftGodot

/// The root of `main.tscn`. It loads the content from the project and opens
/// on the title menu (`MenuView`), where the player picks a mode and a seed.
/// An option that names a game (`--mode`, `--seed`, `--objective`,
/// `--actions`, `--gallery`, ...) skips the menu and starts the breach run
/// (the default), the region breach, a crack run (addendum 03) or a
/// contract. ESC pauses any of them (`PauseLayer`). It draws
/// the screen for the phase: the crack with its reward and end dialogs, or
/// the map or a battle with theirs. Each action redraws the whole screen
/// from the state; the screens hold no state of their own.
///
/// Command-line options after `--` (for testing and screenshots):
/// `--mode crack|contract`, `--crack-actions play:0:1,use:2,swap:0:1,turn:0:K,
/// drop:0,guess,hold,take:0,remove:0,skip,logout`, `--server ID` (one crack
/// instead of the run),
/// `--hover X,Y` (moves the mouse there, for a tooltip screenshot),
/// `--live card:0,slot:1,guess` (plays these one at a time with the
/// animations, `--live-gap S` apart, then quits; with Godot's
/// `--write-movie` it records a crack),
/// `--seed N`, `--actions attack:1,play:0,end`, `--click X,Y`, `--press X,Y`,
/// `--move X,Y` and `--release X,Y` (repeatable, in order: the mouse through
/// Godot's input, to test the wiring and a drag; each waits for the cards to
/// land, except while a card is held),
/// `--escape` (repeatable; presses ESC, in order with the clicks),
/// `--screenshot out.png` (saves the window after the clicks, then quits)
/// `--quit` (quits after the first frame, for a headless check),
/// `--no-crt` (no scan lines or glow over the screen) and
/// `--gallery NAME` (shows one component sheet instead of the game; see
/// `Gallery`), `--no-music` (starts without the soundtrack; M mutes it
/// in play) and `--music-audition map:10:1@0,sysop:80:3@30` (holds those
/// moods on the music's clock instead of following the game; see
/// `MusicAudition`).
@Godot
final class NoCarrierGame: Control {
    var content: ContentPack?
    var session: ContractSession?
    var crack: CrackPlay?
    var breach: BreachPlay?
    /// The run of breaches: the deck and the next server.
    var breachRun: BreachRun?
    var breachRole: String?
    var breachOwned: Int?
    /// `--mode regions`: the region breach (addendum 05) instead of the chain.
    var breachRegions = false
    /// `--deck`: the run starts with these programs instead of the starter.
    var breachDeck: [String]?
    /// The breach screen's parts, for the card a click launches.
    private var breachRefs: BreachView.Refs?
    /// The ambient activity round the breach; it outlives each redraw.
    var ambient: AmbientFeed?
    /// Types the rig panels' new lines out; it outlives each redraw.
    private let console = Console()
    /// Whether the breach on screen has typed its panels in yet.
    var consoleBooted = false
    private var crackServer: String?
    /// The page inside the screen, which a shake moves; the background
    /// behind it stays, so the window's edge never shows.
    private var screenPage: Control?
    private var screen: Control?
    private var screenshotPath: String?
    /// The CRT overlay, hidden on the planning desk.
    var crt: CanvasLayer?
    /// `--objective`: the contract every new game starts.
    private var objectiveID = "takeover"
    /// The options the game started with, kept for a start from the menu.
    var launch = LaunchOptions(arguments: [])
    /// The menu's choice, kept across redraws and games.
    var menuChoice = MenuView.Choice()
    /// The title menu is on screen.
    var menuShown = false
    /// HOW TO PLAY is open over the menu or the pause.
    var helpOpen = false
    /// ESC's pause, over whatever is on screen; nil while playing.
    var pause: CanvasLayer?
    /// Storage is full and the player picked contract loot `choice`: which
    /// deck card goes.
    var replacingLoot: Int?
    private var framesUntilShot = 0
    private var clicks: [PointerStep] = []
    private var hover: Vector2?
    private var quitWhenDrawn = false
    /// An animation is playing; clicks wait for it.
    var animating = false
    /// Starts the animation one frame after the screen is drawn, once the
    /// layout has given every control its size.
    private var pendingAnimation: (() -> Void)?
    /// `--live`: inputs played one at a time, as a player would, with the
    /// animations; then the game quits. For recordings.
    private var liveInputs: [LiveInput] = []
    private var liveMode = false
    private var liveWait = 1.0
    private var liveGap = 0.6
    /// `--live` points at a card before it clicks it, as a player would.
    private var livePointed = false
    /// The soundtrack (`Audio/`), told the state and events after each action.
    var music: MusicPlayer?
    /// The hand and its piles in a breach or a fight. It outlives each
    /// redraw, so that the cards can move.
    var hand: HandLayer?
    /// The fight the hand belongs to, by node; nil for a breach.
    var handNode: Int?
    /// The contract action being drawn, for the hand's flights.
    var contractAction: ContractAction?

    override func _ready() {
        theme = Phosphor.theme()
        setAnchorsAndOffsetsPreset(.fullRect)
        let options = LaunchOptions(arguments: OS.getCmdlineUserArgs().map { String($0) })
        screenshotPath = options.screenshot
        quitWhenDrawn = options.quit
        clicks = options.clicks
        hover = options.hover.map { Vector2(x: $0.x, y: $0.y) }
        // A tooltip waits for the mouse to rest, so a hover shot waits too.
        framesUntilShot = hover == nil ? 5 : 90
        do throws(ContentLoadError) {
            content = try ContentLoader.load(source: "res://content") { name throws(ContentLoadError) in
                let path = "res://content/\(name)"
                guard FileAccess.fileExists(path: path) else { return nil }
                return Data(FileAccess.getFileAsString(path: path).utf8)
            }
        } catch {
            GD.printErr("NO CARRIER: CONTENT ERROR \(error.description)")
            show(message: "CONTENT ERROR\n\(error.description.uppercased())")
            return
        }
        if !options.noCRT && options.gallery == nil {
            crt = CRTOverlay.attach(to: self)
        }
        launch = options
        menuChoice.objectiveID = options.objective
        if options.startsGame {
            start(options)
        } else {
            showMenu()
        }
    }

    /// Starts the game `options` name: the part of `_ready` after the
    /// content, which the menu's DIAL IN also runs.
    func start(_ options: LaunchOptions) {
        closePause()
        menuShown = false
        if options.music, music == nil, let content {
            let start: MusicContext =
                switch options.mode {
                case "crack": .crack
                case "contract": .map
                case "regions": .fight
                default: .breach
                }
            music = MusicPlayer(parent: self, content: content, start: start, audition: options.musicAudition)
        }
        liveGap = options.liveGap ?? liveGap
        if options.mode == "breach" || options.mode == "regions" {
            breachRegions = options.mode == "regions"
            breachDeck = options.deck
            breachRole = options.role
            breachOwned = options.owned
            newBreach(seed: options.seed)
            if let gallery = options.gallery, let breach {
                replace(with: Gallery.makeBreach(gallery, play: breach))
                return
            }
            liveInputs = LaunchOptions.parseBreachLive(options.live ?? "").map { .breach($0) }
            liveMode = !liveInputs.isEmpty
            redraw()
            if let breach {
                GD.print(
                    "NO CARRIER: BREACH \(breach.state.server.name) TURN \(breach.state.turn) DEPTH \(breach.engine.depth(breach.state))"
                )
            }
            return
        }
        if options.mode == "crack" {
            crackServer = options.server
            newCrack(seed: options.seed)
            for action in options.crackActions { crack?.send(action) }
            liveInputs = LaunchOptions.parseLive(options.live ?? "").map { .crack($0) }
            liveMode = !liveInputs.isEmpty
            if let gallery = options.gallery, let crack {
                replace(with: Gallery.makeCrack(gallery, play: crack))
                return
            }
            redraw()
            if let crack {
                // One line for the CI smoke test, as for a contract below.
                let server = crack.crack?.server.name ?? "-"
                GD.print(
                    "NO CARRIER: CRACK \(server) TURN \(crack.crack?.turn ?? 0) PHASE \(crack.state.phase.screenName)"
                )
            }
            return
        }
        objectiveID = options.objective
        newContract(seed: options.seed)
        for action in options.actions { session?.send(action) }
        liveInputs = LaunchOptions.parse(options.live ?? "").map { .contract($0) }
        liveMode = !liveInputs.isEmpty
        if let gallery = options.gallery, let session {
            replace(with: Gallery.make(gallery, session: session))
            return
        }
        redraw()
        if let session {
            // One line for the CI smoke test: the extension loaded, the
            // content validated and the actions reached the engine.
            GD.print("NO CARRIER: \(session.state.network.orgName) PHASE \(session.state.phase.screenName)")
        }
    }

    override func _process(delta: Double) {
        music?.pump()
        hand?.update(delta: delta)
        if let pending = pendingAnimation {
            pendingAnimation = nil
            pending()
        }
        if breach != nil {
            ambient?.tick(delta)
            console.tick(delta)
        }
        if liveMode {
            playLive(delta: delta)
            return
        }
        // The clicks and the screenshot wait for the cards to land, except
        // while a card is held: a drag moves on every frame.
        if let hand, !hand.isSettled, !hand.isHolding { return }
        if !clicks.isEmpty {
            click(clicks.removeFirst())
            return
        }
        if let position = hover {
            hover = nil
            let event = InputEventMouseMotion()
            event.position = position
            event.globalPosition = position
            Input.parseInputEvent(event)
            Input.flushBufferedEvents()
            return
        }
        if quitWhenDrawn {
            getTree()?.quit()
            return
        }
        guard let path = screenshotPath else { return }
        framesUntilShot -= 1
        guard framesUntilShot <= 0 else { return }
        screenshotPath = nil
        if let image = getViewport()?.getTexture()?.getImage() {
            _ = image.savePng(path: path)
            GD.print("SCREENSHOT \(path)")
        }
        getTree()?.quit()
    }

    /// A left click, pressed and released, as if from the mouse.
    override func _input(event: InputEvent?) {
        guard pause == nil, let event, let hand, hand.handle(event) else { return }
        getViewport()?.setInputAsHandled()
    }

    override func _unhandledInput(event: InputEvent?) {
        guard let key = event as? InputEventKey, key.pressed, !key.echo, key.keycode == .escape else { return }
        escape()
        getViewport()?.setInputAsHandled()
    }

    func newContract(seed: UInt64?) {
        guard let content else { return }
        dropHand()
        replacingLoot = nil
        let seed = seed ?? UInt64(GD.randi()) << 32 | UInt64(GD.randi())
        do throws(SessionError) {
            session = try ContractSession(content: content, seed: seed, objectiveID: objectiveID)
        } catch {
            show(message: error.description)
        }
    }

    func send(_ action: ContractAction) {
        let logCount = session?.log.count ?? 0
        let fight = session?.state.fight
        let wasFighting = session.map(\.state.phase.showsBattle) ?? false
        session?.send(action)
        if let session, let screen {
            let fighting = session.state.phase.showsBattle
            if !wasFighting, fighting, case .fight(let node, _, _) = session.state.phase {
                dialIn(node: node, session: session, screen: screen)
                return
            }
            if wasFighting, !fighting {
                hangUp(screen: screen)
                return
            }
        }
        contractAction = action
        redraw()
        contractAction = nil
        shakeIfRefused(action)
        // When the turn ends the fight, the overlay for the new phase says
        // what happened, so the banner shows only while the fight goes on.
        if case .fight(.endTurn) = action, let session, let fight, let integrity = session.state.fight?.integrity {
            TurnBanner.present(
                TurnBanner.make(
                    ended: fight.turn, lines: Array(session.log.dropFirst(logCount)),
                    took: max(fight.integrity - integrity, 0)),
                hurt: integrity < fight.integrity, over: self)
        }
    }

    private func newCrack(seed: UInt64?) {
        guard var crackContent = content?.crack else {
            show(message: "CONTENT ERROR\nCRACK.JSON IS MISSING")
            return
        }
        if let crackServer, crackContent.server(crackServer) != nil {
            crackContent.run.servers = [crackServer]
        }
        let seed = seed ?? UInt64(GD.randi()) << 32 | UInt64(GD.randi())
        crack = CrackPlay(content: crackContent, seed: seed)
    }

    private func handle(_ input: CrackView.Input) {
        guard !animating, let before = crack else { return }
        switch input {
        case .send(let action): crack?.send(action)
        case .card(let index): crack?.clickCard(index)
        case .slot(let index): crack?.clickSlot(index)
        case .turn(let slot, let step): crack?.turnDial(slot, step: step)
        case .drop:
            if let card = crack?.selectedCard { crack?.send(.crack(.drop(handIndex: card))) }
        }
        guard let after = crack else { return }
        // A click that only picked a card or a slot changes no rule state.
        let acted = after.log.count != before.log.count
        redrawCrack(after, events: acted ? after.lastEvents : [], previousAlarm: before.crack?.alarm ?? 0)
    }

    /// Draws the crack. With `events`, the board is drawn alone and they
    /// play out on it first; a reward or the end of the run comes after.
    private func redrawCrack(_ play: CrackPlay, events: [CrackRunEvent] = [], previousAlarm: Int = 0) {
        music?.follow(crack: play, events: events)
        let input: (CrackView.Input) -> Void = { [weak self] input in self?.handle(input) }
        guard let crack = play.crack else {
            replace(with: Phosphor.label("NO CRACK"))
            return
        }
        let (board, refs) = CrackView.make(play, crack: crack, input: input)
        let animate = !events.isEmpty
        switch (play.state.phase, animate) {
        case (.cracking, _), (_, true):
            replace(with: board)
        case (.reward(let cards, let next), false):
            replace(with: Overlay.over(board, CrackOverlay.reward(play, cards: cards, next: next) { input(.send($0)) }))
        case (.won, false), (.lost, false):
            replace(
                with: Overlay.over(
                    board,
                    CrackOverlay.ended(play) { [weak self] in
                        self?.newCrack(seed: nil)
                        self?.redraw()
                    }))
        }
        guard let holder = screen, let page = screenPage else { return }
        let stage = CrackAnimator.Stage.attach(to: holder, shaker: page)
        let alarmMax = play.content.alarm.max
        // The pressure shows the alarm as it now is, so with an animation it
        // waits for the reveal: shown first, it would give the verdict away.
        let pressure = {
            if !crack.isOver { CrackAnimator.urgency(alarm: crack.alarm, max: alarmMax, refs: refs, stage: stage) }
        }
        guard animate else {
            pressure()
            return
        }
        animating = true
        CrackAnimator.prepare(events, refs: refs, previousAlarm: previousAlarm, alarmMax: alarmMax)
        pendingAnimation = { [weak self] in
            CrackAnimator.run(events, refs: refs, stage: stage, previousAlarm: previousAlarm, alarmMax: alarmMax) {
                guard let self else { return }
                self.animating = false
                pressure()
                // The crack ended: now the reward or the end of the run.
                guard let play = self.crack else { return }
                if case .cracking = play.state.phase { return }
                self.redrawCrack(play)
            }
        }
    }

    /// `--live`: the next input once the last animation is done and a
    /// beat has passed; then quits.
    private func playLive(delta: Double) {
        guard !animating else { return }
        liveWait -= delta
        guard liveWait <= 0 else { return }
        guard !liveInputs.isEmpty else {
            getTree()?.quit()
            return
        }
        if case .breach(.card(let index)) = liveInputs.first, !livePointed,
            let rect = hand?.globalRect(index)
        {
            livePointed = true
            let event = InputEventMouseMotion()
            event.position = rect.getCenter()
            event.globalPosition = event.position
            Input.parseInputEvent(event)
            Input.flushBufferedEvents()
            liveWait = 0.35
            return
        }
        livePointed = false
        switch liveInputs.removeFirst() {
        case .crack(let input): handle(input)
        case .breach(let input): handle(input)
        case .contract(let action): send(action)
        }
        liveWait = liveInputs.isEmpty ? 3.0 : liveGap
    }

    private func handle(_ input: BreachView.Input) {
        guard !animating, let before = breach else { return }
        var clicked: Int?
        var endedTurn: Int?
        switch input {
        case .card(let index):
            breach?.clickCard(index)
            if before.state.board == nil { clicked = index }
        case .region(let index):
            clicked = before.selectedCard
            breach?.clickRegion(index)
        case .end:
            breach?.send(.endTurn)
            endedTurn = before.state.turn
        case .jackOut: breach?.send(.jackOut)
        }
        guard let after = breach else { return }
        let acted = after.log.count != before.log.count
        let events = acted ? after.lastEvents : []
        let launch = clicked.flatMap { index in
            BreachView.launch(index, play: before, hand: hand, events: events, feed: ambient)
        }
        ambient?.react(events, play: after, after: launch == nil ? 0.1 : CardFX.windUp + CardFX.flight)
        let learned = Self.learned(before: before, after: after)
        redrawBreach(
            after, events: events,
            before: BreachAnimator.Before(
                alarm: before.state.alarm, password: before.state.password, launch: launch, endedTurn: endedTurn),
            learned: learned)
    }

    /// Draws the breach; with `events`, plays them out first, and the end
    /// dialog comes after.
    private func redrawBreach(
        _ play: BreachPlay, events: [BreachEvent] = [],
        before: BreachAnimator.Before = BreachAnimator.Before(alarm: 0, password: 0), learned: [String] = []
    ) {
        music?.follow(breach: play, events: events)
        let input: (BreachView.Input) -> Void = { [weak self] input in self?.handle(input) }
        let (view, refs) = BreachView.make(play, input: input)
        breachRefs = refs
        // A refused card shakes and says why, at once; nothing else moves.
        let refusals = events.compactMap { if case .rejected(let reason) = $0 { reason } else { nil } }
        let animates = !events.isEmpty && refusals.count < events.count
        let board = breachWithHand(view, refs: refs, play: play, events: events, played: before.launch?.index) {
            input(.card($0))
        }
        console.clear()
        if !consoleBooted {
            // The dial-up: both rigs type themselves in.
            consoleBooted = true
            console.type(refs.rigRows, after: 0.3)
            console.type(refs.serverRows, after: 0.3)
        } else if !learned.isEmpty {
            console.type(refs.serverRows.filter { learned.contains($0.label) }, after: 0.5)
        }
        ambient?.bind(refs.ambient, alarm: play.state.alarm, max: play.content.alarm.max)
        if play.state.isOver && events.isEmpty {
            replace(
                with: Overlay.over(
                    board,
                    breachEnded(play) { [weak self] in
                        self?.newBreach(seed: nil)
                        self?.redraw()
                    }))
            return
        }
        replace(with: board)
        guard let holder = screen, let page = screenPage else { return }
        let stage = CrackAnimator.Stage.attach(to: holder, shaker: page)
        let max = play.content.alarm.max
        let pressure = {
            if !play.state.isOver {
                CrackAnimator.pressure(
                    alarm: play.state.alarm, max: max, bar: refs.alarmBar, labels: [refs.alarmTitle, refs.alarmValue],
                    stage: stage)
            }
        }
        guard !events.isEmpty else {
            pressure()
            return
        }
        if !animates {
            pressure()
            if let index = before.launch?.index, let reason = refusals.first {
                pendingAnimation = { [weak self] in
                    CardFX.refuse(index, hand: self?.hand, reason: reason.label, layer: stage.layer)
                }
            }
            return
        }
        animating = true
        BreachAnimator.prepare(events, refs: refs, play: play, before: before)
        pendingAnimation = { [weak self] in
            BreachAnimator.run(events, refs: refs, play: play, stage: stage, before: before) {
                guard let self else { return }
                self.animating = false
                pressure()
                if let play = self.breach, play.state.isOver { self.redrawBreach(play) }
            }
        }
    }

    func redraw() {
        if menuShown {
            showMenu()
            return
        }
        if let breach {
            redrawBreach(breach)
            return
        }
        if let crack {
            redrawCrack(crack)
            return
        }
        guard let session else { return }
        music?.follow(contract: session)
        let send: (ContractAction) -> Void = { [weak self] action in self?.send(action) }
        let page: Control
        // The desk is not a monitor: no CRT over it, and it runs to the edges.
        var onDesk = true
        switch session.state.phase {
        case .map:
            page = DeskMapView.make(session, send: send)
        case .fight(let node, let fight, _):
            onDesk = false
            page = battle(session, node: node, fight: fight, interactive: true, send: send)
        case .accessChoice(let node, let fight, _):
            onDesk = false
            page = Overlay.over(
                battle(session, node: node, fight: fight, interactive: false, send: send),
                Overlay.accessChoice(node: node, send: send))
        case .reward(_, let choices):
            page = Overlay.over(DeskMapView.make(session, send: send), loot(session, choices: choices))
        case .upgrade(_, let choices, _):
            page = Overlay.over(DeskMapView.make(session, send: send), Overlay.upgrade(choices, send: send))
        case .over(let outcome):
            page = Overlay.over(
                DeskMapView.make(session, send: send),
                Overlay.ended(
                    session, outcome: outcome,
                    actions: Overlay.EndActions(
                        again: { [weak self] in
                            self?.newContract(seed: nil)
                            self?.redraw()
                        },
                        retry: { [weak self] in
                            self?.newContract(seed: session.state.seed)
                            self?.redraw()
                        },
                        menu: { [weak self] in self?.toMenu() })))
        }
        if !session.state.phase.showsBattle { dropHand() }
        crt?.visible = !onDesk
        replace(with: page, margin: onDesk ? 0 : 16)
    }

    /// Desk to battle: the zoom, the modem, the CRT warming up.
    private func dialIn(node: Int, session: ContractSession, screen: Control) {
        animating = true
        let machine = session.state.network.nodes[node].machine
        let lines = [
            "ATDT 555-0\(100 + node)", "CARRIER \(machine.modem.name)", "CONNECT \(machine.hostname)",
        ]
        DialTransition.dialIn(
            on: self, screen: screen, toward: DeskMapView.screenPoint(of: node, in: session.state.network),
            lines: lines,
            swap: { [weak self] in
                self?.redraw()
                return self?.screen
            },
            done: { [weak self] in self?.animating = false })
    }

    /// Battle to desk: NO CARRIER, the monitor switching off, the desk.
    private func hangUp(screen: Control) {
        animating = true
        DialTransition.hangUp(
            on: self, screen: screen,
            swap: { [weak self] in
                self?.redraw()
                return self?.screen
            },
            done: { [weak self] in self?.animating = false })
    }

    func show(message: String) {
        let label = Phosphor.label(message, color: Phosphor.red, size: 20)
        label.autowrapMode = .wordSmart
        replace(with: label)
    }

    func replace(with page: Control, margin inset: Int32 = 16) {
        if let screen {
            removeChild(node: screen)
            screen.queueFree()
        }
        let margin = MarginContainer()
        margin.setAnchorsAndOffsetsPreset(.fullRect)
        for side in ["left", "right", "top", "bottom"] {
            margin.addThemeConstantOverride(name: StringName("margin_\(side)"), constant: inset)
        }
        let background = ColorRect()
        background.color = Phosphor.background
        background.setAnchorsAndOffsetsPreset(.fullRect)
        background.mouseFilter = .ignore
        let holder = Control()
        holder.setAnchorsAndOffsetsPreset(.fullRect)
        holder.addChild(node: background)
        margin.addChild(node: page)
        holder.addChild(node: margin)
        addChild(node: holder)
        screen = holder
        screenPage = margin
    }
}

/// A scripted mouse step from the command line: `--click`, `--press`,
/// `--move` or `--release`.
struct PointerStep {
    enum Kind: String {
        case click, press, move, release
        /// ESC, pressed and released.
        case escape
    }

    let kind: Kind
    let x: Float
    let y: Float
}

/// The options after `--` on the Godot command line.
struct LaunchOptions {
    var seed: UInt64?
    var actions: [ContractAction] = []
    var screenshot: String?
    var clicks: [PointerStep] = []
    /// Moves the mouse here after the clicks, for a tooltip screenshot.
    var hover: (x: Float, y: Float)?
    var quit = false
    var gallery: String?
    /// `breach` (the default), `regions` (the region breach), `crack` or
    /// `contract`.
    var mode = "breach"
    var crackActions: [CrackRunAction] = []
    /// `--live`, read by the mode's own parser.
    var live: String?
    /// `--role` for a breach: kiosk, corporate or root.
    var role: String?
    /// `--owned` for a breach: the owned neighbours, instead of the roll.
    var owned: Int?
    /// `--deck a,b,c` for a breach: the run's starting deck, by card id.
    var deck: [String]?
    var liveGap: Double?
    var server: String?
    /// `--no-crt`: no scan lines or glow over the screen.
    var noCRT = false
    /// `--objective` for a contract, by id from objectives.json.
    var objective = "takeover"
    /// `--no-music` turns the soundtrack off.
    var music = true
    /// `--music-audition` holds these moods instead of following the game.
    var musicAudition: MusicAudition?

    /// Whether an option names a game to start. Without one, the game opens
    /// on the menu; `--screenshot`, the pointer steps, `--quit`, `--no-crt`
    /// and the music options do not count.
    var startsGame: Bool {
        seed != nil || !actions.isEmpty || gallery != nil || mode != "breach" || modeGiven || !crackActions.isEmpty
            || live != nil || role != nil || owned != nil || deck != nil || server != nil || objectiveGiven
    }
    private var modeGiven = false
    private var objectiveGiven = false

    init(arguments: [String]) {
        var rest = arguments[...]
        while let flag = rest.popFirst() {
            switch flag {
            case "--seed": seed = rest.popFirst().flatMap(Seed.parse)
            case "--screenshot": screenshot = rest.popFirst()
            case "--quit": quit = true
            case "--no-crt": noCRT = true
            case "--no-music": music = false
            case "--music-audition":
                let text = rest.popFirst() ?? ""
                musicAudition = MusicAudition(text)
                if musicAudition == nil { GD.printErr("NO CARRIER: MUSIC AUDITION NOT READ: \(text)") }
            case "--gallery": gallery = rest.popFirst()
            case "--actions": actions = rest.popFirst().map(Self.parse) ?? []
            case "--mode":
                modeGiven = true
                let value = rest.popFirst() ?? mode
                if ["breach", "regions", "crack", "contract"].contains(value) {
                    mode = value
                } else {
                    GD.printErr("NO CARRIER: --mode \(value) is not breach, crack or contract; playing breach")
                }
            case "--objective":
                objectiveGiven = true
                objective = rest.popFirst() ?? objective
            case "--role": role = rest.popFirst()
            case "--owned": owned = rest.popFirst().flatMap { Int($0) }
            case "--deck": deck = rest.popFirst().map { $0.split(separator: ",").map(String.init) }
            case "--server": server = rest.popFirst()
            case "--crack-actions": crackActions = rest.popFirst().map(Self.parseCrack) ?? []
            case "--live": live = rest.popFirst()
            case "--live-gap": liveGap = rest.popFirst().flatMap { Double($0) }
            case "--hover":
                let parts = (rest.popFirst() ?? "").split(separator: ",").compactMap { Float($0) }
                if parts.count == 2 { hover = (parts[0], parts[1]) }
            case "--escape": clicks.append(PointerStep(kind: .escape, x: 0, y: 0))
            case "--click", "--press", "--move", "--release":
                let kind = PointerStep.Kind(rawValue: String(flag.dropFirst(2))) ?? .click
                let parts = (rest.popFirst() ?? "").split(separator: ",").compactMap { Float($0) }
                if parts.count == 2 { clicks.append(PointerStep(kind: kind, x: parts[0], y: parts[1])) }
            default: GD.print("NO CARRIER: ignored option \(flag)")
            }
        }
    }

    /// `attack:1,play:0,end,claim,ghost,wait,skip,take:0,upgrade:0`.
    static func parse(_ text: String) -> [ContractAction] {
        text.split(separator: ",").compactMap { word in
            let parts = word.split(separator: ":")
            let number = parts.count > 1 ? Int(parts[1]) : nil
            switch (parts.first.map(String.init), number) {
            case ("attack", let node?): return .attack(node: node)
            case ("scan", let node?): return .scan(node: node)
            case ("play", let index?): return .fight(.play(handIndex: index))
            case ("take", let choice?): return .takeReward(choice: choice, replacing: nil)
            case ("upgrade", let choice?): return .chooseUpgrade(choice: choice)
            case ("end", nil): return .fight(.endTurn)
            case ("logout", nil): return .fight(.logout)
            case ("claim", nil): return .claim
            case ("ghost", nil): return .ghost
            case ("wait", nil): return .wait
            case ("skip", nil): return .skipReward
            default: return nil
            }
        }
    }

    /// `play:0:1,use:2,swap:0:1,turn:0:K,drop:0,guess,hold,take:0,remove:0,
    /// skip,logout`. Numbers count from 0.
    static func parseCrack(_ text: String) -> [CrackRunAction] {
        text.split(separator: ",").compactMap { word in
            let parts = word.split(separator: ":").map(String.init)
            let numbers = parts.dropFirst().compactMap { Int($0) }
            switch (parts.first, numbers.count) {
            case ("play", 2): return .crack(.play(handIndex: numbers[0], slot: numbers[1]))
            case ("use", 1): return .crack(.use(handIndex: numbers[0]))
            case ("swap", 2): return .crack(.swap(numbers[0], numbers[1]))
            case ("drop", 1): return .crack(.drop(handIndex: numbers[0]))
            case ("turn", 1) where parts.count == 3: return .crack(.turn(slot: numbers[0], symbol: parts[2]))
            case ("guess", 0): return .crack(.guess)
            case ("hold", 0): return .crack(.hold)
            case ("logout", 0): return .crack(.logout)
            case ("take", 1): return .take(numbers[0])
            case ("remove", 1): return .remove(numbers[0])
            case ("skip", 0): return .skip
            default: return nil
            }
        }
    }

    /// `--live`: clicks as a player makes them, `card:N`, `slot:N`,
    /// `dial:SLOT:1` or `dial:SLOT:-1`, `drop`, and any `--crack-actions`
    /// word. Numbers count from 0.
    static func parseLive(_ text: String) -> [CrackView.Input] {
        text.split(separator: ",").compactMap { word in
            let parts = word.split(separator: ":").map(String.init)
            let numbers = parts.dropFirst().compactMap { Int($0) }
            switch (parts.first, numbers.count) {
            case ("card", 1): return .card(numbers[0])
            case ("slot", 1): return .slot(numbers[0])
            case ("dial", 2): return .turn(slot: numbers[0], step: numbers[1])
            case ("drop", 0): return .drop
            default: return parseCrack(String(word)).first.map { .send($0) }
            }
        }
    }

    /// `--live` for a breach: `card:N` (from 0), `end`, `jack`.
    /// `card:N`, `end`, `jack`; in a region breach `card:N@R` picks up
    /// card N and drops it on region R (from 1).
    static func parseBreachLive(_ text: String) -> [BreachView.Input] {
        text.split(separator: ",").flatMap { word -> [BreachView.Input] in
            let parts = word.split(separator: ":").map(String.init)
            switch (parts.first, parts.count) {
            case ("card", 2):
                let target = parts[1].split(separator: "@").compactMap { Int($0) }
                guard let card = target.first else { return [] }
                return target.count == 2 ? [.card(card), .region(target[1] - 1)] : [.card(card)]
            case ("end", 1): return [.end]
            case ("jack", 1): return [.jackOut]
            default: return []
            }
        }
    }
}

/// One `--live` input, for the mode being played.
enum LiveInput {
    case crack(CrackView.Input)
    case breach(BreachView.Input)
    case contract(ContractAction)
}
