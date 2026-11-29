import CarrierCore
import SwiftGodot

/// A breach: the server and the alarm across the top; what is known of the
/// server and the sysop's next move on the left; the chain in the middle,
/// each depth with its prize, the access held above it and JACK OUT below;
/// the log; the programs along the bottom.
enum BreachView {
    enum Input {
        case card(Int)
        case drop
        case end
        case jackOut
    }

    /// The parts an animation moves (`BreachAnimator`).
    final class Refs {
        var alarmBar = ProgressBar()
        var alarmValue = Label()
        var alarmTitle = Label()
        var stages: [(depth: Int, view: Control)] = []
        var chips: [(id: String, view: Control)] = []
        var properties = Control()
        var sysop = Control()
        var jackOut = Button()
        var log = Control()
        /// Each card's holder (which a draw fades in) and the card itself
        /// (which lifts, flies and shakes).
        var hand: [Control] = []
        var faces: [Control] = []
        var discard = Control()
        var ttyLines: [Label] = []
        var syslogLines: [Label] = []
        var wireLines: [Label] = []
        var password = ProgressBar()
        var passwordLabel = Label()
        var running = Control()

        var ambient: AmbientView.Refs? {
            AmbientView.refs(tty: ttyLines, syslog: syslogLines, wire: wireLines)
        }
    }

    static func make(_ play: BreachPlay, input: @escaping (Input) -> Void) -> (view: Control, refs: Refs) {
        let refs = Refs()
        let state = play.state
        let root = Phosphor.vbox(separation: 10)
        root.addChild(node: header(play, refs: refs))
        let middle = Phosphor.hbox(separation: 16)
        middle.sizeFlagsVertical = .expandFill
        middle.addChild(node: side(play, refs: refs))
        middle.addChild(node: chain(play, refs: refs, input: input))
        middle.addChild(node: serverSide(refs: refs))
        root.addChild(node: middle)
        let log = LogPanel.make(play.log, lines: 4)
        refs.log = log
        root.addChild(node: log)
        root.addChild(node: hand(play, state: state, refs: refs, input: input))
        return (root, refs)
    }

    private static func header(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let row = Phosphor.hbox(separation: 24)
        let role = play.content.role(state.server.roleID)?.name ?? ""
        row.addChild(node: Phosphor.label("\(role): \(state.server.name)", color: Phosphor.bright, size: 22))
        row.addChild(node: Phosphor.label("TURN \(state.turn)"))
        row.addChild(node: Phosphor.spacer())
        let max = play.content.alarm.max
        let title = Phosphor.label("ALARM", color: Phosphor.green)
        row.addChild(node: title)
        let bar = ProgressBar()
        bar.maxValue = Double(Swift.max(max, 1))
        bar.value = Double(min(state.alarm, max))
        bar.showPercentage = false
        bar.customMinimumSize = Vector2(x: 240, y: 18)
        bar.sizeFlagsVertical = .shrinkCenter
        bar.addThemeStyleboxOverride(name: "fill", stylebox: Phosphor.box(fill: Phosphor.red, border: Phosphor.red))
        row.addChild(node: bar)
        let value = Phosphor.label("\(min(state.alarm, max))/\(max)", color: Phosphor.green)
        row.addChild(node: value)
        refs.alarmBar = bar
        refs.alarmValue = value
        refs.alarmTitle = title
        let energy = Phosphor.hbox(separation: 4)
        energy.addChild(node: Phosphor.label("ENERGY"))
        for index in 0..<Swift.max(state.energy, play.content.energy) {
            let pip = ColorRect()
            pip.color = index < state.energy ? Phosphor.bright : Phosphor.dim
            pip.customMinimumSize = Vector2(x: 14, y: 14)
            pip.sizeFlagsVertical = .shrinkCenter
            energy.addChild(node: pip)
        }
        row.addChild(node: energy)
        return Phosphor.panel(row)
    }

    /// What is known of the server, and what the sysop will do.
    private static func side(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let column = Phosphor.vbox(separation: 12)
        column.customMinimumSize = Vector2(x: 300, y: 0)
        let properties = Phosphor.vbox(separation: 4)
        properties.addChild(node: Phosphor.label("THE SERVER", color: Phosphor.bright, size: 18))
        for line in play.engine.describe(state) {
            let unknown = line.hasPrefix("?")
            properties.addChild(
                node: Phosphor.label(
                    unknown ? line + " (UNKNOWN)" : line, color: unknown ? Phosphor.amber : Phosphor.green))
        }
        let propertiesPanel = Phosphor.panel(properties)
        refs.properties = propertiesPanel
        column.addChild(node: propertiesPanel)

        let sysop = Phosphor.vbox(separation: 4)
        sysop.addChild(node: Phosphor.label("SYSOP", color: Phosphor.bright, size: 18))
        if let plan = state.sysopPlan {
            let when = BreachEngine.when(turns: state.sysopIn)
            let line = Phosphor.label(
                "\(plan.label)\n\(when)", color: state.sysopIn == 0 ? Phosphor.red : Phosphor.amber, size: 18)
            line.autowrapMode = .wordSmart
            sysop.addChild(node: line)
        }
        let sysopPanel = Phosphor.panel(sysop)
        refs.sysop = sysopPanel
        column.addChild(node: sysopPanel)

        let running = Phosphor.vbox(separation: 4)
        running.addChild(
            node: Phosphor.label(
                "RUNNING  \(state.daemons.count)/\(play.content.ram) RAM", color: Phosphor.bright, size: 18))
        if state.daemons.isEmpty {
            running.addChild(node: Phosphor.label("NOTHING", color: Phosphor.dim))
        }
        for daemon in state.daemons {
            let name = play.content.card(daemon.cardID)?.name ?? daemon.cardID
            let wait = daemon.turnsLeft.map { "  \($0) TURNS" } ?? ""
            running.addChild(node: Phosphor.label(name + wait, color: Phosphor.green))
        }
        let runningPanel = Phosphor.panel(running)
        refs.running = runningPanel
        column.addChild(node: runningPanel)
        let tty = AmbientView.feed(title: "TTY0  YOUR TERMINAL", lines: 16, minimumLines: 3)
        refs.ttyLines = tty.labels
        column.addChild(node: tty.panel)
        let note = Phosphor.label("DEEPER ACCESS WAKES THE SYSOP.", color: Phosphor.dim, size: 12)
        note.autowrapMode = .wordSmart
        column.addChild(node: note)
        return column
    }

    /// The access held as chips, the depths as stages with their prizes,
    /// and JACK OUT with what it would keep.
    private static func chain(_ play: BreachPlay, refs: Refs, input: @escaping (Input) -> Void) -> Control {
        let state = play.state
        let content = play.content
        let depth = play.engine.depth(state)
        let column = Phosphor.vbox(separation: 16)
        column.sizeFlagsHorizontal = .expandFill
        column.alignment = .center
        column.addChild(node: Phosphor.spacer())

        let chips = Phosphor.hbox(separation: 8)
        chips.alignment = .center
        for access in content.access {
            let held = state.access.contains(access.id)
            let chip = Phosphor.label(access.label, color: held ? Phosphor.background : Phosphor.dim, size: 15)
            chip.horizontalAlignment = .center
            chip.customMinimumSize = Vector2(x: 96, y: 28)
            chip.addThemeStyleboxOverride(
                name: "normal",
                stylebox: Phosphor.box(
                    fill: held ? Phosphor.bright : Phosphor.background, border: held ? Phosphor.bright : Phosphor.dim,
                    padding: 3))
            refs.chips.append((access.id, chip))
            chips.addChild(node: chip)
        }
        column.addChild(node: chips)

        let stages = Phosphor.hbox(separation: 6)
        stages.alignment = .center
        for (index, prize) in content.prizes.enumerated() {
            if index > 0 {
                stages.addChild(
                    node: Phosphor.label(">", color: prize.depth <= depth ? Phosphor.bright : Phosphor.dim, size: 34))
            }
            let reached = prize.depth <= depth
            let banked = state.banked.contains(prize.depth)
            let box = Phosphor.vbox(separation: 6)
            let name = Phosphor.label(prize.name, color: reached ? Phosphor.background : Phosphor.green, size: 20)
            name.horizontalAlignment = .center
            box.addChild(node: name)
            let text = Phosphor.label(prize.text, color: reached ? Phosphor.background : Phosphor.dim, size: 12)
            text.autowrapMode = .wordSmart
            text.horizontalAlignment = .center
            box.addChild(node: text)
            if banked {
                let tag = Phosphor.label("BANKED", color: Phosphor.background, size: 12)
                tag.horizontalAlignment = .center
                box.addChild(node: tag)
            }
            let panel = PanelContainer()
            panel.customMinimumSize = Vector2(x: 168, y: 118)
            let fill = reached ? (prize.depth == content.maxDepth ? Phosphor.amber : Phosphor.bright) : Phosphor.panel
            panel.addThemeStyleboxOverride(
                name: "panel",
                stylebox: Phosphor.box(
                    fill: fill, border: reached ? Phosphor.bright : Phosphor.dim, width: 2, padding: 10))
            panel.addChild(node: box)
            refs.stages.append((prize.depth, panel))
            stages.addChild(node: panel)
        }
        column.addChild(node: stages)
        column.addChild(node: passwordMeter(play, refs: refs))

        let prize = play.engine.prize(of: state)
        let jack = Phosphor.button(prize.map { "JACK OUT WITH \($0.name)" } ?? "JACK OUT EMPTY-HANDED") {
            input(.jackOut)
        }
        jack.customMinimumSize = Vector2(x: 360, y: 52)
        jack.addThemeFontSizeOverride(name: "font_size", fontSize: 20)
        jack.addThemeColorOverride(name: "font_color", color: Phosphor.amber)
        jack.addThemeStyleboxOverride(
            name: "normal", stylebox: Phosphor.box(fill: Phosphor.panel, border: Phosphor.amber, width: 2))
        jack.tooltipText = "LEAVE NOW AND KEEP THIS. A TRACE KEEPS ONLY WHAT IS BANKED."
        jack.sizeFlagsHorizontal = .shrinkCenter
        refs.jackOut = jack
        column.addChild(node: jack)
        column.addChild(node: Phosphor.spacer())
        column.addChild(node: AmbientView.wire(&refs.wireLines))
        return column
    }

    /// The server's side: its log, under the corner kept free for a rig
    /// panel.
    private static func serverSide(refs: Refs) -> Control {
        let column = Phosphor.vbox(separation: 8)
        column.customMinimumSize = Vector2(x: 270, y: 0)
        let corner = Control()
        corner.customMinimumSize = Vector2(x: 0, y: 96)
        column.addChild(node: corner)
        let log = AmbientView.feed(title: "SYSLOG  THE SERVER", lines: 32, minimumLines: 4)
        refs.syslogLines = log.labels
        column.addChild(node: log.panel)
        return column
    }

    /// A hand card as the hand shows it.
    static func model(_ play: BreachPlay, card: BreachCard) -> BreachCardView.Model {
        let state = play.state
        return BreachCardView.Model(
            card: card, rules: play.engine.rules(card),
            refusal: state.isOver ? nil : play.engine.refusal(card, in: state)?.label,
            gamble: play.engine.gamble(card, in: state), dropping: play.dropping)
    }

    private static func hand(
        _ play: BreachPlay, state: BreachState, refs: Refs, input: @escaping (Input) -> Void
    ) -> Control {
        let row = Phosphor.hbox(separation: 10)
        row.addChild(node: PileView.make("DRAW", count: state.drawPile.count))
        let cards = Phosphor.hbox(separation: 10)
        cards.sizeFlagsHorizontal = .expandFill
        cards.alignment = .center
        for (index, instance) in state.hand.enumerated() {
            guard let card = play.content.card(instance.cardID) else { continue }
            let face = BreachCardView.make(model(play, card: card)) { input(.card(index)) }
            let slot = CardFX.hoverSlot(face)
            refs.hand.append(slot)
            refs.faces.append(face)
            cards.addChild(node: slot)
        }
        row.addChild(node: cards)
        let discard = PileView.make("DISCARD", count: state.discardPile.count)
        refs.discard = discard
        row.addChild(node: discard)
        let buttons = Phosphor.vbox(separation: 6)
        let end = Phosphor.button("END TURN") { input(.end) }
        end.customMinimumSize = Vector2(x: 170, y: 56)
        end.addThemeFontSizeOverride(name: "font_size", fontSize: 20)
        end.tooltipText = "THE SYSOP'S CLOCK MOVES. DRAW BACK UP."
        buttons.addChild(node: end)
        let drop = Phosphor.button(play.dropping ? "CANCEL DROP" : "DROP A CARD  \(play.content.dropCost)") {
            input(.drop)
        }
        drop.tooltipText = "THEN CLICK A CARD TO DROP IT."
        buttons.addChild(node: drop)
        row.addChild(node: buttons)
        return row
    }

    /// The CREDENTIALS stage's lock: the password meter, shown in full once
    /// the policy is known; and whether a combo is set up.
    private static func passwordMeter(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let row = Phosphor.hbox(separation: 10)
        row.alignment = .center
        let cracked = state.access.contains("login")
        row.addChild(node: Phosphor.label("PASSWORD", color: cracked ? Phosphor.dim : Phosphor.bright, size: 18))
        let bar = ProgressBar()
        bar.maxValue = Double(max(state.passwordMax, 1))
        bar.value = Double(cracked ? 0 : state.password)
        bar.showPercentage = false
        bar.customMinimumSize = Vector2(x: 300, y: 20)
        bar.sizeFlagsVertical = .shrinkCenter
        bar.addThemeStyleboxOverride(name: "fill", stylebox: Phosphor.box(fill: Phosphor.amber, border: Phosphor.amber))
        row.addChild(node: bar)
        let left = play.engine.passwordLeft(state)
        let text = cracked ? "CRACKED" : (left.map { "\($0)/\(state.passwordMax)" } ?? "?? POLICY UNKNOWN")
        let label = Phosphor.label(text, color: cracked ? Phosphor.bright : Phosphor.amber, size: 16)
        row.addChild(node: label)
        if left == nil && !cracked { bar.modulate = Color(r: 1, g: 1, b: 1, a: 0.35) }
        if state.primed {
            row.addChild(node: Phosphor.label("SET UP: FIRE A PAYLOAD", color: Phosphor.bright, size: 16))
        }
        refs.password = bar
        refs.passwordLabel = label
        return row
    }
}

extension BreachView {
    /// The card clicked at `index` on the screen `refs` drew from `play`,
    /// ready to fly (`CardFX.strike`), with what it did (`events`).
    static func launch(
        _ index: Int, play: BreachPlay, refs: Refs?, events: [BreachEvent], feed: AmbientFeed?
    ) -> CardFX.Launch? {
        guard let face = refs?.faces[safe: index], let instance = play.state.hand[safe: index],
            let card = play.content.card(instance.cardID)
        else { return nil }
        let power = CardFX.power(of: card, events: events)
        let tokens = (0..<(6 + power)).map { _ in feed?.token() ?? "NOP" }
        return CardFX.Launch(
            index: index, model: model(play, card: card), rect: face.getGlobalRect(), power: power, tokens: tokens)
    }
}
