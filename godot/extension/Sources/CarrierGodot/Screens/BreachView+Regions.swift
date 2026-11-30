import CarrierCore
import SwiftGodot

/// The region breach (addendum 05) on the breach screen: the window, then
/// the three regions, each a fight between the sysop's ICE (top) and your
/// programs (bottom), with the region's rule and the sysop's next moves on
/// it; the sysop's rig on the right, mirroring yours. The ambient feeds
/// recede: they are mood, not information.
extension BreachView {
    static var ambientDim: Color { Color(r: 1, g: 1, b: 1, a: 0.35) }

    static func regions(_ play: BreachPlay, refs: Refs, input: @escaping (Input) -> Void) -> Control {
        let column = Phosphor.vbox(separation: 10)
        column.sizeFlagsHorizontal = .expandFill
        column.addChild(node: window(play, refs: refs))
        let row = Phosphor.hbox(separation: 10)
        row.sizeFlagsVertical = .expandFill
        for index in play.state.board?.regions.indices ?? 0..<0 {
            row.addChild(node: regionPanel(play, index: index, refs: refs, input: input))
        }
        column.addChild(node: row)
        let jack = jackOutButton(play, refs: refs, input: input)
        column.addChild(node: jack)
        // No NET panel here: the board needs the room, and the wire is mood.
        return column
    }

    /// A box per turn of the window, this one lit, and the goal.
    private static func window(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let window = play.content.regions?.window ?? 0
        let row = Phosphor.hbox(separation: 6)
        row.alignment = .center
        row.addChild(node: Phosphor.label("TURN", color: Phosphor.green, size: 16))
        for turn in 1...max(window, 1) {
            let current = turn == state.turn
            let box = Phosphor.label("\(turn)", color: current ? Phosphor.background : Phosphor.green, size: 16)
            box.horizontalAlignment = .center
            box.customMinimumSize = Vector2(x: 28, y: 28)
            let fill = current ? Phosphor.bright : (turn < state.turn ? Phosphor.dim : Phosphor.background)
            box.addThemeStyleboxOverride(
                name: "normal", stylebox: Phosphor.box(fill: fill, border: Phosphor.green, padding: 2))
            row.addChild(node: box)
        }
        let held = play.engine.heldRegions(state).count
        let needed = play.content.regions?.hold ?? 0
        row.addChild(
            node: Phosphor.label(
                "   HOLD \(needed) OF 3 WHEN TURN \(window) ENDS.  YOU HOLD \(held)",
                color: held >= needed ? Phosphor.bright : Phosphor.amber, size: 18))
        refs.window = row
        return row
    }

    /// A card's size on the board: small, but a card.
    static var boardCard: Vector2 { Vector2(x: 54, y: 70) }
    /// The picture on a board card, under its power.
    static var boardArt: Vector2 { Vector2(x: 50, y: 32) }

    private static func regionPanel(
        _ play: BreachPlay, index: Int, refs: Refs, input: @escaping (Input) -> Void
    ) -> Control {
        let state = play.state
        let engine = play.engine
        guard let region = state.board?.regions[index] else { return Control() }
        let slots = play.content.regions?.slots ?? 4
        let holding = engine.holds(index, in: state)
        let selected = play.selectedCard
        let preview = selected.map { engine.preview($0, into: index, in: state) }
        let legal =
            selected.map { engine.rejection(of: .playInto(handIndex: $0, region: index), in: state) == nil } ?? false

        let box = Phosphor.vbox(separation: 4)
        box.addChild(node: centred(region.name, color: Phosphor.bright, size: 22))
        box.addChild(node: rule(play, index: index))

        // The sysop's side: its total, its cards in their slots, and what
        // it will do here next.
        box.addChild(node: total("SYSOP", engine.power(of: index, player: false, in: state), Phosphor.amber))
        let iceCards = region.ice.map { unit in
            (unit.uid, boardCardView(engine.sysopName(unit), power: unit.power, keyword: nil, color: Phosphor.amber))
        }
        box.addChild(node: slotRow(iceCards, slots: slots, refs: refs))
        let next = Phosphor.vbox(separation: 2)
        next.customMinimumSize = Vector2(x: 0, y: 40)
        if region.trapped { next.addChild(node: plate("HONEYPOT: YOUR NEXT CARD HERE IS DELETED", Phosphor.red)) }
        for move in state.board?.sysopNext ?? [] where move.region == index {
            guard let card = engine.content.regions?.sysopCard(move.card.cardID) else { continue }
            next.addChild(node: plate("NEXT: " + card.telegraph, Phosphor.red))
        }
        box.addChild(node: next)

        // The tug between the two sides, then yours.
        box.addChild(
            node: tug(
                player: engine.power(of: index, player: true, in: state),
                ice: engine.power(of: index, player: false, in: state)))
        let programs = region.programs.map { unit in
            let card = engine.content.card(unit.cardID)
            let name = unit.stolen ? engine.sysopName(unit) : (card?.name ?? unit.cardID)
            let keyword = unit.stolen ? "STOLEN" : (unit.hidden ? "HIDDEN" : card?.ability?.keyword)
            return (
                unit.uid,
                boardCardView(
                    name, power: engine.unitPower(unit, in: index, state: state), keyword: keyword,
                    color: unit.hidden ? Phosphor.dim : Phosphor.green,
                    picture: unit.stolen ? nil : (cardID: unit.cardID, uid: unit.uid, dimmed: unit.hidden))
            )
        }
        box.addChild(node: slotRow(programs, slots: slots, refs: refs))
        box.addChild(node: total("YOU", engine.power(of: index, player: true, in: state), Phosphor.bright))
        let status = Phosphor.label(
            holding ? "YOU HOLD IT" : "SYSOP HOLDS IT", color: holding ? Phosphor.background : Phosphor.red, size: 16)
        status.horizontalAlignment = .center
        status.addThemeStyleboxOverride(
            name: "normal",
            stylebox: Phosphor.box(
                fill: holding ? Phosphor.bright : Phosphor.background, border: holding ? Phosphor.bright : Phosphor.red,
                padding: 2))
        box.addChild(node: status)
        // Always there, so the panel never changes height.
        let hint = centred(
            preview.map { "PLAY HERE: " + $0 } ?? " ", color: legal ? Phosphor.bright : Phosphor.red, size: 13)
        hint.customMinimumSize = Vector2(x: 0, y: 20)
        box.addChild(node: hint)

        let panel = PanelContainer()
        panel.sizeFlagsHorizontal = .expandFill
        panel.customMinimumSize = Vector2(x: 236, y: 0)
        let border =
            selected != nil ? (legal ? Phosphor.bright : Phosphor.dim) : (holding ? Phosphor.green : Phosphor.dim)
        panel.addThemeStyleboxOverride(
            name: "panel",
            stylebox: Phosphor.box(
                fill: Phosphor.panel, border: border, width: selected != nil && legal ? 4 : 2, padding: 6))
        panel.addChild(node: box)
        let button = Button()
        button.flat = true
        for name in ["normal", "pressed", "hover", "focus"] {
            button.addThemeStyleboxOverride(name: StringName(name), stylebox: StyleBoxEmpty())
        }
        button.pressed.connect { input(.region(index)) }
        panel.addChild(node: button)
        refs.regions.append((region.name, panel))
        return panel
    }

    /// A side's cards in a fixed row of slots; empty slots show as outlines,
    /// so a region never grows.
    private static func slotRow(_ cards: [(Int, Control)], slots: Int, refs: Refs) -> Control {
        let row = Phosphor.hbox(separation: 4)
        row.alignment = .center
        for slot in 0..<slots {
            if slot < cards.count {
                refs.units.append((cards[slot].0, cards[slot].1))
                row.addChild(node: cards[slot].1)
            } else {
                let empty = Panel()
                empty.customMinimumSize = boardCard
                empty.addThemeStyleboxOverride(
                    name: "panel",
                    stylebox: Phosphor.box(fill: Color(r: 0, g: 0, b: 0, a: 0), border: Phosphor.dim, padding: 0))
                empty.modulate = Color(r: 1, g: 1, b: 1, a: 0.5)
                row.addChild(node: empty)
            }
        }
        return row
    }

    /// A card on the board: its name, its power big over its picture (your
    /// programs have one; the sysop's ICE does not), its keyword.
    private static func boardCardView(
        _ name: String, power: Int, keyword: String?, color: Color,
        picture: (cardID: String, uid: Int, dimmed: Bool)? = nil
    ) -> Control {
        let card = PanelContainer()
        card.customMinimumSize = boardCard
        card.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.background, border: color, width: 1, padding: 1))
        let face = Phosphor.vbox(separation: 0)
        // Sized by the name's longest word so it fits on one line of the
        // card; two lines high, so every name in the content shows whole.
        let longest = name.split(separator: " ").map(\.count).max() ?? 0
        let title = Phosphor.label(name, color: color, size: longest <= 9 ? 9 : (longest == 10 ? 8 : 7))
        title.autowrapMode = .wordSmart
        title.horizontalAlignment = .center
        title.customMinimumSize = Vector2(x: 0, y: 24)
        face.addChild(node: title)
        let value = Phosphor.label("\(power)", color: color, size: 22)
        value.horizontalAlignment = .center
        if let picture {
            // The power sits on the picture, outlined so it stays legible.
            let stack = Control()
            stack.customMinimumSize = boardArt
            let art = CardArtView.make(
                cardID: picture.cardID, deck: .breach, size: boardArt, arriving: false, dimmed: picture.dimmed,
                seed: picture.uid)
            art.setAnchorsAndOffsetsPreset(.fullRect)
            stack.addChild(node: art)
            value.setAnchorsAndOffsetsPreset(.fullRect)
            value.verticalAlignment = .center
            value.addThemeColorOverride(name: "font_outline_color", color: Phosphor.background)
            value.addThemeConstantOverride(name: "outline_size", constant: 6)
            stack.addChild(node: value)
            face.addChild(node: stack)
        } else {
            face.addChild(node: value)
        }
        let tag = Phosphor.label(keyword ?? "", color: Phosphor.dim, size: 8)
        tag.horizontalAlignment = .center
        face.addChild(node: tag)
        card.addChild(node: face)
        return card
    }

    /// The region's rule in big words, once revealed; until then, when.
    private static func rule(_ play: BreachPlay, index: Int) -> Control {
        let box = Phosphor.vbox(separation: 1)
        if let rule = play.engine.activeRule(of: index, in: play.state) {
            box.addChild(node: centred(rule.name, color: Phosphor.amber, size: 20))
            box.addChild(node: centred(rule.text, color: Phosphor.green, size: 14))
        } else {
            box.addChild(node: centred("???", color: Phosphor.dim, size: 20))
            box.addChild(node: centred("ITS RULE SHOWS ON TURN \(index + 1)", color: Phosphor.dim, size: 13))
        }
        let panel = Phosphor.panel(box)
        panel.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.amber, padding: 6))
        return panel
    }

    private static func total(_ side: String, _ value: Int, _ color: Color) -> Control {
        let row = Phosphor.hbox(separation: 6)
        row.addChild(node: Phosphor.label(side, color: color, size: 15))
        row.addChild(node: Phosphor.spacer())
        row.addChild(node: Phosphor.label("\(value)", color: color, size: 26))
        return row
    }

    private static func plate(_ text: String, _ color: Color) -> Control {
        let label = centred(text, color: color, size: 13)
        label.addThemeStyleboxOverride(
            name: "normal", stylebox: Phosphor.box(fill: Phosphor.background, border: color, padding: 3))
        return label
    }

    /// Your share of the region's power: past the middle, you hold it.
    private static func tug(player: Int, ice: Int) -> Control {
        let bar = ProgressBar()
        bar.maxValue = Double(max(player + ice, 1))
        bar.value = Double(player)
        bar.showPercentage = false
        bar.customMinimumSize = Vector2(x: 0, y: 14)
        bar.addThemeStyleboxOverride(
            name: "background", stylebox: Phosphor.box(fill: Phosphor.amber, border: Phosphor.amber))
        bar.addThemeStyleboxOverride(
            name: "fill", stylebox: Phosphor.box(fill: Phosphor.bright, border: Phosphor.bright))
        return bar
    }

    private static func centred(_ text: String, color: Color, size: Int32) -> Label {
        let label = Phosphor.label(text, color: color, size: size)
        label.horizontalAlignment = .center
        label.autowrapMode = .wordSmart
        return label
    }

    /// The sysop's side: its rig, mirroring yours, its hand as card backs,
    /// its next moves, and its log, dimmed.
    static func sysopSide(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let column = Phosphor.vbox(separation: 10)
        column.customMinimumSize = Vector2(x: 300, y: 0)
        let rig = Phosphor.vbox(separation: 4)
        let title = Phosphor.label("SYSOP RIG", color: Phosphor.amber, size: 18)
        title.tooltipText = play.content.regions?.sysopRig(state.server.roleID)?.cpu ?? ""
        title.mouseFilter = .pass
        rig.addChild(node: title)
        for spec in play.engine.sysopSpecs(state) {
            let row = Phosphor.hbox(separation: 6)
            row.addChild(node: Phosphor.label(spec.label, color: Phosphor.dim, size: 13))
            row.addChild(node: Phosphor.label(spec.value ?? "", color: Phosphor.amber, size: 13))
            row.addChild(node: Phosphor.spacer())
            row.addChild(node: Phosphor.label(spec.effect, color: Phosphor.amber, size: 13))
            rig.addChild(node: row)
        }
        if state.board?.knownSpecs.contains(.hand) == true {
            let backs = Phosphor.hbox(separation: 4)
            for _ in 0..<(state.board?.sysopHand.count ?? 0) {
                let back = ColorRect()
                back.color = Phosphor.amber
                back.customMinimumSize = Vector2(x: 22, y: 30)
                backs.addChild(node: back)
            }
            rig.addChild(node: backs)
        }
        let traits = play.engine.sysopTraitLines(state)
        if !traits.isEmpty {
            rig.addChild(node: Phosphor.label("TRAITS", color: Phosphor.amber, size: 15))
            for trait in traits {
                if let text = trait.text {
                    let line = Phosphor.label("\(trait.name)\n  \(text)", color: Phosphor.amber, size: 13)
                    line.autowrapMode = .wordSmart
                    rig.addChild(node: line)
                } else {
                    let unknown = Phosphor.label(trait.name, color: Phosphor.dim, size: 12)
                    unknown.tooltipText = "FOUND WHEN IT FIRES, BY HOLDING REGIONS, OR BY FINGERPRINT"
                    unknown.mouseFilter = .pass
                    rig.addChild(node: unknown)
                }
            }
        }
        // Moves aimed at a region show on that region; only the rest here.
        for move in state.board?.sysopNext ?? [] where move.region == nil {
            guard let card = play.content.regions?.sysopCard(move.card.cardID) else { continue }
            rig.addChild(node: Phosphor.label("NEXT: " + card.telegraph, color: Phosphor.red, size: 13))
        }
        let panel = Phosphor.panel(rig)
        panel.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.panel, border: Phosphor.amber, padding: 8))
        refs.sysopRig = panel
        refs.sysop = panel
        refs.properties = panel
        column.addChild(node: panel)
        let log = AmbientView.feed(title: "SYSLOG  THE SERVER", lines: 32, minimumLines: 3)
        refs.syslogLines = log.labels
        log.panel.modulate = ambientDim
        column.addChild(node: log.panel)
        return column
    }
}
