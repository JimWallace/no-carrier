import CarrierCore
import SwiftGodot

/// A breach: the server and the alarm across the top; what is known of the
/// server and the sysop's next move on the left; the chain in the middle,
/// each depth with its prize, the access held above it and JACK OUT below;
/// the log; the programs along the bottom.
enum BreachView {
    enum Input {
        case card(Int)
        /// Region breach: a click on a region.
        case region(Int)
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
        var endTurn = Button()
        var log = Control()
        /// The empty places that `HandLayer` draws the hand and the piles
        /// over; it moves the cards (draws, lifts, flies and shakes them).
        var anchors: HandLayer.Anchors?
        /// The hand drawn over them, once the screen is up.
        var hand: HandLayer?
        var discard = Control()
        var ttyLines: [Label] = []
        var syslogLines: [Label] = []
        var wireLines: [Label] = []
        var password = ProgressBar()
        var passwordLabel = Label()
        var running = Control()
        /// The rig panels' lines, for the console to type out.
        var rigRows: [BreachRigPanels.Row] = []
        var serverRows: [BreachRigPanels.Row] = []
        /// Region breach: each region's panel, each card on the board by
        /// uid, the window row and the sysop's rig.
        var regions: [(name: String, panel: Control)] = []
        var units: [(uid: Int, view: Control)] = []
        var window = Control()
        var sysopRig = Control()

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
        let chain = chain(play, refs: refs, input: input)
        middle.addChild(node: chain)
        middle.addChild(node: serverSide(play, refs: refs))
        root.addChild(node: middle)
        let log = LogPanel.make(play.log, lines: play.state.board != nil ? 3 : 4)
        refs.log = log
        root.addChild(node: log)
        root.addChild(node: hand(play, state: state, refs: refs, stage: chain, input: input))
        return (root, refs)
    }

    private static func header(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let row = Phosphor.hbox(separation: 24)
        let role = play.content.role(state.server.roleID)?.name ?? ""
        row.addChild(node: Phosphor.label("\(role): \(state.server.name)", color: Phosphor.bright, size: 22))
        // The region breach has its own turn row.
        if state.board == nil { row.addChild(node: Phosphor.label("TURN \(state.turn)")) }
        row.addChild(node: Phosphor.spacer())
        let max = play.content.alarm.max
        let title = Phosphor.label("ALARM", color: Phosphor.green)
        // A server without noise shows no alarm at all.
        let noisy = play.engine.alarmCounts(state)
        if noisy { row.addChild(node: title) }
        let bar = ProgressBar()
        bar.maxValue = Double(Swift.max(max, 1))
        bar.value = Double(min(state.alarm, max))
        bar.showPercentage = false
        bar.customMinimumSize = Vector2(x: 240, y: 18)
        bar.sizeFlagsVertical = .shrinkCenter
        bar.addThemeStyleboxOverride(name: "fill", stylebox: Phosphor.box(fill: Phosphor.red, border: Phosphor.red))
        let value = Phosphor.label("\(min(state.alarm, max))/\(max)", color: Phosphor.green)
        if noisy {
            row.addChild(node: bar)
            row.addChild(node: value)
        }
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

    /// The player's side: the rig, and the terminal under it.
    private static func side(_ play: BreachPlay, refs: Refs) -> Control {
        let column = Phosphor.vbox(separation: 10)
        column.customMinimumSize = Vector2(x: 300, y: 0)
        column.addChild(node: BreachRigPanels.player(play, refs: refs))
        let tty = AmbientView.feed(title: "TTY0  YOUR TERMINAL", lines: 16, minimumLines: 3)
        refs.ttyLines = tty.labels
        if play.state.board != nil { tty.panel.modulate = ambientDim }
        column.addChild(node: tty.panel)
        return column
    }

    /// The access held as chips, the depths as stages with their prizes,
    /// and JACK OUT with what it would keep.
    private static func chain(_ play: BreachPlay, refs: Refs, input: @escaping (Input) -> Void) -> Control {
        if play.state.board != nil { return regions(play, refs: refs, input: input) }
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
            panel.customMinimumSize = Vector2(x: 150, y: 118)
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

        column.addChild(node: jackOutButton(play, refs: refs, input: input))
        column.addChild(node: Phosphor.spacer())
        column.addChild(node: AmbientView.wire(&refs.wireLines))
        return column
    }

    /// JACK OUT, with what it would keep.
    static func jackOutButton(_ play: BreachPlay, refs: Refs, input: @escaping (Input) -> Void) -> Control {
        let prize = play.engine.prize(of: play.state)
        let label: String
        if play.state.board != nil {
            let held = play.engine.depth(play.state)
            label =
                prize.map { "JACK OUT NOW: KEEP \($0.name) (\(held) HELD AT TURN START)" }
                ?? "JACK OUT NOW: KEEP NOTHING"
        } else {
            label = prize.map { "JACK OUT WITH \($0.name)" } ?? "JACK OUT EMPTY-HANDED"
        }
        let jack = Phosphor.button(label) {
            input(.jackOut)
        }
        jack.customMinimumSize = Vector2(x: 360, y: 52)
        jack.addThemeFontSizeOverride(name: "font_size", fontSize: 20)
        jack.addThemeColorOverride(name: "font_color", color: Phosphor.amber)
        jack.addThemeStyleboxOverride(
            name: "normal", stylebox: Phosphor.box(fill: Phosphor.panel, border: Phosphor.amber, width: 2))
        jack.tooltipText =
            play.state.board != nil
            ? "LEAVE NOW. HOLD \(play.content.regions?.hold ?? 2) WHEN THE LAST TURN ENDS FOR ROOT."
            : "LEAVE NOW AND KEEP THIS. A TRACE KEEPS ONLY WHAT IS BANKED."
        jack.sizeFlagsHorizontal = .shrinkCenter
        refs.jackOut = jack
        return jack
    }

    /// The server's side: its rig, the sysop's next move, and its log.
    private static func serverSide(_ play: BreachPlay, refs: Refs) -> Control {
        if play.state.board != nil { return sysopSide(play, refs: refs) }
        let state = play.state
        let column = Phosphor.vbox(separation: 10)
        column.customMinimumSize = Vector2(x: 320, y: 0)
        column.addChild(node: BreachRigPanels.server(play, refs: refs))
        let sysop = Phosphor.vbox(separation: 2)
        let every = play.content.role(state.server.roleID)?.sysopEvery ?? 1
        let head = Phosphor.hbox(separation: 8)
        head.addChild(node: Phosphor.label("SYSOP", color: Phosphor.bright, size: 18))
        head.addChild(node: Phosphor.spacer())
        head.addChild(
            node: Phosphor.label(every <= 1 ? "EVERY TURN" : "EVERY \(every) TURNS", color: Phosphor.dim, size: 12))
        sysop.addChild(node: head)
        if let plan = state.sysopPlan {
            let when = BreachEngine.when(turns: state.sysopIn)
            let line = Phosphor.label(
                "\(plan.label) \(when)", color: state.sysopIn == 0 ? Phosphor.red : Phosphor.amber, size: 16)
            line.autowrapMode = .wordSmart
            sysop.addChild(node: line)
        }
        let sysopPanel = Phosphor.panel(sysop)
        refs.sysop = sysopPanel
        column.addChild(node: sysopPanel)
        let log = AmbientView.feed(title: "SYSLOG  THE SERVER", lines: 32, minimumLines: 3)
        refs.syslogLines = log.labels
        column.addChild(node: log.panel)
        return column
    }

    /// A hand card as the hand shows it.
    static func model(_ play: BreachPlay, card: BreachCard, selected: Bool = false) -> BreachCardView.Model {
        let state = play.state
        guard state.board != nil else {
            return BreachCardView.Model(
                card: card, rules: play.engine.rules(card),
                refusal: state.isOver ? nil : play.engine.refusal(card, in: state)?.label,
                gamble: play.engine.gamble(card, in: state))
        }
        let rules = play.engine.regionRules(card)
        return BreachCardView.Model(
            card: card, rules: selected ? "CLICK A REGION. " + rules : rules,
            refusal: state.isOver ? nil : play.engine.contestRefusal(card, in: state)?.label,
            showNoise: play.engine.alarmCounts(state), power: card.power, compact: true)
    }

    /// The hand as `HandLayer` shows it: each card's face, and the piles.
    static func deck(_ play: BreachPlay) -> HandLayer.Deck {
        let state = play.state
        let cards: [HandLayer.Deck.Card] = state.hand.compactMap { instance in
            guard let card = play.content.card(instance.cardID) else { return nil }
            let selected = play.selectedCard.map { state.hand[safe: $0]?.uid == instance.uid } ?? false
            let model = model(play, card: card, selected: selected)
            let look = [model.refusal ?? "", model.rules, model.gamble.joined(separator: ",")]
            return HandLayer.Deck.Card(uid: instance.uid, look: look.joined(separator: "|")) { arriving in
                BreachCardView.make(model, arriving: arriving, seed: instance.uid) {}
            }
        }
        let running = state.daemons.map(\.card.uid)
        let piles = state.drawPile + state.discardPile
        return HandLayer.Deck(
            hand: cards, drawPile: state.drawPile.map(\.uid), discardPile: state.discardPile.map(\.uid),
            running: running, all: (state.hand + piles).map(\.uid) + running)
    }

    /// The draw pile, the hand and the discard pile, as empty places that
    /// `HandLayer` draws over, and the buttons.
    private static func hand(
        _ play: BreachPlay, state: BreachState, refs: Refs, stage: Control, input: @escaping (Input) -> Void
    ) -> Control {
        let row = Phosphor.hbox(separation: 10)
        let height = BreachCardView.size(compact: state.board != nil).y + 10
        let draw = place(width: 70, height: height)
        row.addChild(node: draw)
        let cards = place(width: 0, height: height)
        cards.sizeFlagsHorizontal = .expandFill
        row.addChild(node: cards)
        let discard = place(width: 70, height: height)
        refs.discard = discard
        row.addChild(node: discard)
        refs.anchors = HandLayer.Anchors(hand: cards, draw: draw, discard: discard, stage: stage, running: refs.running)
        let buttons = Phosphor.vbox(separation: 6)
        buttons.sizeFlagsVertical = .shrinkCenter
        let end = Phosphor.button("END TURN") { input(.end) }
        end.customMinimumSize = Vector2(x: 170, y: 56)
        end.addThemeFontSizeOverride(name: "font_size", fontSize: 20)
        end.tooltipText =
            state.board != nil
            ? "THE SYSOP PLAYS WHAT IT SHOWED. YOU KEEP YOUR HAND AND DRAW ONE."
            : "DISCARD THE HAND. THE SYSOP'S CLOCK MOVES. DRAW A NEW HAND."
        refs.endTurn = end
        buttons.addChild(node: end)
        row.addChild(node: buttons)
        return row
    }

    /// An empty control that holds a place in the row.
    private static func place(width: Float, height: Float) -> Control {
        let place = Control()
        place.customMinimumSize = Vector2(x: width, y: height)
        place.mouseFilter = .ignore
        return place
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
    /// The card clicked at `index` in the hand drawn from `play`, ready to
    /// fly (`CardFX.strike`), with what it did (`events`).
    static func launch(
        _ index: Int, play: BreachPlay, hand: HandLayer?, events: [BreachEvent], feed: AmbientFeed?
    ) -> CardFX.Launch? {
        guard let rect = hand?.globalRect(index), let instance = play.state.hand[safe: index],
            let card = play.content.card(instance.cardID)
        else { return nil }
        let power = CardFX.power(of: card, events: events)
        let tokens = (0..<(6 + power)).map { _ in feed?.token() ?? "NOP" }
        return CardFX.Launch(
            index: index, model: model(play, card: card), rect: rect, power: power, tokens: tokens)
    }
}
