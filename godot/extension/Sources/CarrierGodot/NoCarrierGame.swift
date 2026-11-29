import CarrierContent
import CarrierCore
import Foundation
import SwiftGodot

/// The root of `main.tscn`. It loads the content from the project, starts a
/// contract, and draws the screen for the contract's phase: the map, or a
/// battle, with the choice screens over them. Each action redraws the whole
/// screen from the state; the screens hold no state of their own.
///
/// Command-line options after `--` (for testing and screenshots):
/// `--seed N`; `--actions attack:1,play:0,end`; `--click X,Y`, `--move X,Y`,
/// `--press X,Y` and `--release X,Y` (repeatable, in order: the mouse
/// through Godot's input, to test the wiring, hovering and dragging);
/// `--screenshot out.png` (saves the window after the mouse steps, then
/// quits); `--record DIR` (saves every frame into `DIR` until the mouse
/// steps are done and the cards have landed, then quits: run Godot with
/// `--fixed-fps 30` for even steps); `--quit` (quits after the first frame,
/// for a headless check); and `--gallery NAME` (shows one component sheet
/// instead of the game; see `Gallery`).
@Godot
final class NoCarrierGame: Control {
    private var content: ContentPack?
    private var session: ContractSession?
    private var screen: Control?
    private var screenshotPath: String?
    private var framesUntilShot = 0
    private var pointer: [PointerStep] = []
    private var quitWhenDrawn = false
    private var recordFolder: String?
    private var recorded = 0
    /// The hand and its piles while a fight is on screen. It outlives each
    /// redraw, so that the cards can move.
    private var hand: HandLayer?

    override func _ready() {
        theme = Phosphor.theme()
        setAnchorsAndOffsetsPreset(.fullRect)
        let options = LaunchOptions(arguments: OS.getCmdlineUserArgs().map { String($0) })
        screenshotPath = options.screenshot
        quitWhenDrawn = options.quit
        recordFolder = options.record
        pointer = options.pointer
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
        newContract(seed: options.seed)
        for action in options.actions { session?.send(action) }
        if let gallery = options.gallery, let session {
            replace(with: Gallery.make(gallery, session: session))
            return
        }
        redraw()
        if let session {
            // One line for the CI smoke test: the extension loaded, the
            // content validated and the actions reached the engine.
            GD.print("NO CARRIER: \(session.state.network.orgName) PHASE \(Self.phaseName(session.state.phase))")
        }
    }

    override func _process(delta: Double) {
        hand?.update(delta: delta)
        if let recordFolder { record(into: recordFolder) }
        // The mouse steps and the screenshot wait for the cards to land,
        // except while a card is held: a drag moves on every frame.
        if let hand, !hand.isSettled, !hand.isHolding { return }
        if !pointer.isEmpty {
            perform(pointer.removeFirst())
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

    /// Saves this frame, and quits once the mouse steps are done and the cards
    /// have landed.
    private func record(into folder: String) {
        guard let image = getViewport()?.getTexture()?.getImage() else { return }
        recorded += 1
        _ = image.savePng(path: "\(folder)/frame-\(String(format: "%04d", recorded)).png")
        let settled = hand?.isSettled ?? true
        if pointer.isEmpty, settled, recorded > 2 {
            GD.print("RECORDED \(recorded) FRAMES")
            getTree()?.quit()
        }
    }

    override func _input(event: InputEvent?) {
        guard let event, let hand, hand.handle(event) else { return }
        getViewport()?.setInputAsHandled()
    }

    /// One scripted mouse step, as if from the mouse.
    private func perform(_ step: PointerStep) {
        let position = Vector2(x: step.x, y: step.y)
        switch step.kind {
        case .move:
            let event = InputEventMouseMotion()
            event.position = position
            event.globalPosition = position
            if hand?.isHolding == true { event.buttonMask = .left }
            Input.parseInputEvent(event)
        case .click, .press, .release:
            let presses: [Bool] =
                switch step.kind {
                case .press: [true]
                case .release: [false]
                case .click, .move: [true, false]
                }
            for pressed in presses {
                let event = InputEventMouseButton()
                event.buttonIndex = .left
                event.pressed = pressed
                event.position = position
                event.globalPosition = position
                Input.parseInputEvent(event)
            }
        }
        Input.flushBufferedEvents()
    }

    private func newContract(seed: UInt64?) {
        guard let content else { return }
        let seed = seed ?? UInt64(GD.randi()) << 32 | UInt64(GD.randi())
        do throws(SessionError) {
            session = try ContractSession(content: content, seed: seed, objectiveID: "takeover")
        } catch {
            show(message: error.description)
        }
    }

    private func send(_ action: ContractAction) {
        session?.send(action)
        redraw(after: action)
    }

    private func redraw(after action: ContractAction? = nil) {
        guard let session else { return }
        let send: (ContractAction) -> Void = { [weak self] action in self?.send(action) }
        let page: Control
        switch session.state.phase {
        case .map:
            page = MapView.make(session, send: send)
        case .fight(let node, let fight, _):
            page = battle(session, node: node, fight: fight, after: action, interactive: true, send: send)
        case .accessChoice(let node, let fight, _):
            page = Overlay.over(
                battle(session, node: node, fight: fight, after: action, interactive: false, send: send),
                Overlay.accessChoice(node: node, send: send))
        case .reward(_, let choices):
            page = Overlay.over(
                MapView.make(session, send: send), Overlay.reward(session, choices: choices, send: send))
        case .upgrade(_, let choices, _):
            page = Overlay.over(MapView.make(session, send: send), Overlay.upgrade(choices, send: send))
        case .over(let outcome):
            page = Overlay.over(
                MapView.make(session, send: send),
                Overlay.ended(session, outcome: outcome) { [weak self] in
                    self?.newContract(seed: nil)
                    self?.redraw()
                })
        }
        if !session.state.phase.isFight {
            hand?.dismantle()
            hand = nil
        }
        replace(with: page)
    }

    /// The battle screen with the hand over it. The hand carries on from
    /// the last redraw in the same fight, and starts afresh in a new one.
    private func battle(
        _ session: ContractSession, node: Int, fight: FightState, after action: ContractAction?,
        interactive: Bool, send: @escaping (ContractAction) -> Void
    ) -> Control {
        let (view, anchors) = BattleView.make(session, node: node, fight: fight, send: send)
        let layer: HandLayer
        if let hand, hand.node == node {
            layer = hand
            layer.root.getParent()?.removeChild(node: layer.root)
        } else {
            hand?.dismantle()
            layer = HandLayer(node: node, content: session.content)
            hand = layer
        }
        layer.sync(
            fight: fight, action: action, events: action == nil ? [] : session.lastFightEvents, refusals: fight.hand.indices.map { session.refusal(forPlaying: $0) },
            anchors: anchors, interactive: interactive, send: send)
        let holder = Control()
        holder.sizeFlagsHorizontal = .expandFill
        holder.sizeFlagsVertical = .expandFill
        holder.mouseFilter = .ignore
        view.setAnchorsAndOffsetsPreset(.fullRect)
        holder.addChild(node: view)
        holder.addChild(node: layer.root)
        return holder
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

extension ContractPhase {
    /// Whether a fight is on screen: a fight, or GHOST or CLAIM over it.
    var isFight: Bool {
        switch self {
        case .fight, .accessChoice: true
        case .map, .reward, .upgrade, .over: false
        }
    }
}

/// A scripted mouse step from the command line.
struct PointerStep {
    enum Kind: String {
        case click, move, press, release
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
    var pointer: [PointerStep] = []
    var quit = false
    var gallery: String?
    var record: String?

    init(arguments: [String]) {
        var rest = arguments[...]
        while let flag = rest.popFirst() {
            switch flag {
            case "--seed": seed = rest.popFirst().flatMap { UInt64($0) }
            case "--screenshot": screenshot = rest.popFirst()
            case "--quit": quit = true
            case "--gallery": gallery = rest.popFirst()
            case "--record": record = rest.popFirst()
            case "--actions": actions = rest.popFirst().map(Self.parse) ?? []
            case "--click", "--move", "--press", "--release":
                let kind = PointerStep.Kind(rawValue: String(flag.dropFirst(2))) ?? .click
                let parts = (rest.popFirst() ?? "").split(separator: ",").compactMap { Float($0) }
                if parts.count == 2 { pointer.append(PointerStep(kind: kind, x: parts[0], y: parts[1])) }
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
