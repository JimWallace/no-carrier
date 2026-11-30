import CarrierContent
import CarrierCore
import Foundation
import SwiftGodot

/// The root of `main.tscn`. It loads the content from the project and opens
/// on the title menu; DIAL IN starts a contract, and the root draws the
/// screen for the contract's phase: the map, or a battle, with the choice
/// screens over them. ESC pauses. Each action redraws the whole screen from
/// the state; the screens hold no state of their own, and the root keeps
/// only what the menu and the dialogs need between redraws.
///
/// Command-line options after `--` (for testing and screenshots):
/// `--seed N` or `--objective ID` (either skips the menu and starts that
/// contract), `--actions attack:1,play:0,end`, `--click X,Y` (repeatable;
/// a mouse click through Godot's input, to test the wiring) and
/// `--escape` (repeatable; presses ESC, in order with the clicks),
/// `--screenshot out.png` (saves the window after the clicks, then quits)
/// `--quit` (quits after the first frame, for a headless check) and
/// `--gallery NAME` (shows one component sheet instead of the game; see
/// `Gallery`).
@Godot
final class NoCarrierGame: Control {
    private var content: ContentPack?
    private var session: ContractSession?
    private var screen: Control?
    private var screenshotPath: String?
    private var framesUntilShot = 0
    private var inputs: [LaunchOptions.Input] = []
    private var quitWhenDrawn = false
    /// The menu's choice, kept so a redraw and the next contract keep it.
    private var choice = MenuView.Choice(objectiveID: "takeover")
    /// A dialog over the current screen that is not a contract phase.
    private var dialog: Dialog?

    private enum Dialog {
        case help
        case paused
        /// Storage is full and the player picked loot `choice`: which card goes.
        case replacing(choice: Int)
    }

    override func _ready() {
        theme = Phosphor.theme()
        setAnchorsAndOffsetsPreset(.fullRect)
        let options = LaunchOptions(arguments: OS.getCmdlineUserArgs().map { String($0) })
        screenshotPath = options.screenshot
        quitWhenDrawn = options.quit
        inputs = options.inputs
        framesUntilShot = 5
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
        choice.objectiveID = options.objective ?? content?.defaultObjective?.id ?? choice.objectiveID
        if let gallery = options.gallery {
            newContract(seed: options.seed)
            if let session { replace(with: Gallery.make(gallery, session: session)) }
            return
        }
        // A seed, an objective or actions on the command line skip the menu,
        // so the smoke test and the screenshots start in the contract.
        if options.seed != nil || options.objective != nil || !options.actions.isEmpty {
            newContract(seed: options.seed)
            for action in options.actions { session?.send(action) }
        }
        redraw()
        if session == nil, content != nil { GD.print("NO CARRIER: MENU") }
        if let session {
            // One line for the CI smoke test: the extension loaded, the
            // content validated and the actions reached the engine.
            GD.print("NO CARRIER: \(session.state.network.orgName) PHASE \(Self.phaseName(session.state.phase))")
        }
    }

    override func _process(delta: Double) {
        if !inputs.isEmpty {
            switch inputs.removeFirst() {
            case .click(let x, let y): click(at: Vector2(x: x, y: y))
            case .escape: press(.escape)
            }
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

    override func _unhandledInput(event: InputEvent?) {
        guard let key = event as? InputEventKey, key.pressed, !key.echo, key.keycode == .escape else { return }
        escape()
        getViewport()?.setInputAsHandled()
    }

    /// ESC closes a dialog, or pauses a contract.
    private func escape() {
        switch dialog {
        case .help where session != nil: dialog = .paused
        case .help, .paused, .replacing: dialog = nil
        case nil: if session != nil { dialog = .paused }
        }
        redraw()
    }

    /// A key, pressed and released, as if from the keyboard.
    private func press(_ key: Key) {
        for pressed in [true, false] {
            let event = InputEventKey()
            event.keycode = key
            event.pressed = pressed
            Input.parseInputEvent(event)
        }
        Input.flushBufferedEvents()
    }

    /// A left click, pressed and released, as if from the mouse.
    private func click(at position: Vector2) {
        for pressed in [true, false] {
            let event = InputEventMouseButton()
            event.buttonIndex = .left
            event.pressed = pressed
            event.position = position
            event.globalPosition = position
            Input.parseInputEvent(event)
        }
        Input.flushBufferedEvents()
    }

    private func newContract(seed: UInt64?) {
        guard let content else { return }
        // A fresh seed comes from Godot's generator; the contract itself
        // draws only from the state's PRNG.
        let seed = seed ?? UInt64(GD.randi()) << 32 | UInt64(GD.randi())
        dialog = nil
        do throws(SessionError) {
            session = try ContractSession(content: content, seed: seed, objectiveID: choice.objectiveID)
        } catch {
            session = nil
            show(message: error.description)
        }
    }

    private func send(_ action: ContractAction) {
        session?.send(action)
        redraw()
    }

    /// DIAL IN on the menu: the typed seed, or a random one.
    private func dial() {
        let text = choice.seedText.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty && Seed.parse(text) == nil {
            choice.seedError = "NOT A SEED: \(text.uppercased())"
            redraw()
            return
        }
        newContract(seed: text.isEmpty ? nil : Seed.parse(text))
        redraw()
    }

    private func toMenu() {
        session = nil
        dialog = nil
        redraw()
    }

    private func redraw() {
        guard let session else {
            replace(with: menu())
            return
        }
        replace(with: contractPage(session))
    }

    private func menu() -> Control {
        guard let content else { return Control() }
        let actions = MenuView.Actions(
            pick: { [weak self] id in
                self?.choice.objectiveID = id
                self?.redraw()
            },
            seedChanged: { [weak self] text in
                self?.choice.seedText = text
                self?.choice.seedError = nil
            },
            dial: { [weak self] in self?.dial() },
            help: { [weak self] in
                self?.dialog = .help
                self?.redraw()
            },
            quit: { [weak self] in self?.getTree()?.quit() })
        let page = MenuView.make(content, choice: choice, actions: actions)
        guard case .help = dialog else { return page }
        return Overlay.over(page, Overlay.howToPlay { [weak self] in self?.escape() })
    }

    private func contractPage(_ session: ContractSession) -> Control {
        let page = phasePage(session)
        let close: () -> Void = { [weak self] in self?.escape() }
        switch dialog {
        case nil: return page
        case .paused:
            return Overlay.over(
                page,
                Overlay.paused(
                    resume: close,
                    help: { [weak self] in
                        self?.dialog = .help
                        self?.redraw()
                    },
                    menu: { [weak self] in self?.toMenu() }))
        case .help: return Overlay.over(page, Overlay.howToPlay(close: close))
        case .replacing(let pick):
            guard case .reward(_, let choices) = session.state.phase, choices.indices.contains(pick) else {
                return page
            }
            return Overlay.over(
                MapView.make(session) { [weak self] in self?.send($0) },
                Overlay.replace(
                    session, taking: choices[pick],
                    delete: { [weak self] index in
                        self?.dialog = nil
                        self?.send(.takeReward(choice: pick, replacing: index))
                    },
                    cancel: close))
        }
    }

    private func phasePage(_ session: ContractSession) -> Control {
        let send: (ContractAction) -> Void = { [weak self] action in self?.send(action) }
        let page: Control
        switch session.state.phase {
        case .map:
            page = MapView.make(session, send: send)
        case .fight(let node, let fight, _):
            page = BattleView.make(session, node: node, fight: fight, send: send)
        case .accessChoice(let node, let fight, _):
            page = Overlay.over(
                BattleView.make(session, node: node, fight: fight, send: send),
                Overlay.accessChoice(node: node, send: send))
        case .reward(_, let choices):
            let full = session.state.deck.count >= session.state.storage
            let pick: (Int) -> Void = { [weak self] index in
                if full {
                    self?.dialog = .replacing(choice: index)
                    self?.redraw()
                } else {
                    self?.send(.takeReward(choice: index, replacing: nil))
                }
            }
            page = Overlay.over(
                MapView.make(session, send: send),
                Overlay.reward(session, choices: choices, pick: pick) { send(.skipReward) })
        case .upgrade(_, let choices, _):
            page = Overlay.over(MapView.make(session, send: send), Overlay.upgrade(choices, send: send))
        case .over(let outcome):
            page = Overlay.over(
                MapView.make(session, send: send),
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
        return page
    }

    static func phaseName(_ phase: ContractPhase) -> String {
        switch phase {
        case .map: "MAP"
        case .fight: "FIGHT"
        case .accessChoice: "ACCESS CHOICE"
        case .reward: "REWARD"
        case .upgrade: "UPGRADE"
        case .over(let outcome): "OVER \(outcome.rawValue.uppercased())"
        }
    }

    private func show(message: String) {
        let label = Phosphor.label(message, color: Phosphor.red, size: 20)
        label.autowrapMode = .wordSmart
        replace(with: label)
    }

    private func replace(with page: Control) {
        if let screen {
            removeChild(node: screen)
            screen.queueFree()
        }
        let margin = MarginContainer()
        margin.setAnchorsAndOffsetsPreset(.fullRect)
        for side in ["left", "right", "top", "bottom"] {
            margin.addThemeConstantOverride(name: StringName("margin_\(side)"), constant: 16)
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
    }
}

/// The options after `--` on the Godot command line.
struct LaunchOptions {
    var seed: UInt64?
    var objective: String?
    var actions: [ContractAction] = []
    var screenshot: String?
    /// Simulated input, in order: clicks and ESC presses.
    var inputs: [Input] = []

    enum Input {
        case click(x: Float, y: Float)
        case escape
    }
    var quit = false
    var gallery: String?

    init(arguments: [String]) {
        var rest = arguments[...]
        while let flag = rest.popFirst() {
            switch flag {
            case "--seed": seed = rest.popFirst().flatMap { UInt64($0) }
            case "--objective": objective = rest.popFirst()?.lowercased()
            case "--screenshot": screenshot = rest.popFirst()
            case "--quit": quit = true
            case "--gallery": gallery = rest.popFirst()
            case "--actions": actions = rest.popFirst().map(Self.parse) ?? []
            case "--click":
                let parts = (rest.popFirst() ?? "").split(separator: ",").compactMap { Float($0) }
                if parts.count == 2 { inputs.append(.click(x: parts[0], y: parts[1])) }
            case "--escape": inputs.append(.escape)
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
}
