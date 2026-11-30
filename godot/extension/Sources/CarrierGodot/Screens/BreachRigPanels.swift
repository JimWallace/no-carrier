import CarrierCore
import SwiftGodot

/// The two rig panels: YOUR RIG in the top left (each part and the number it
/// stands for, the daemon slots in RAM, the relic slots) and THE SERVER in
/// the top right (its hardware and properties, each with what it does to
/// this breach; `??` until learned). The words come from `BreachEngine`.
enum BreachRigPanels {
    /// A panel line whose value and effect a console can type out.
    struct Row {
        let label: String
        let value: Label
        let effect: Label
        let valueText: String
        let effectText: String
    }

    static let size: Int32 = 13

    static func player(_ play: BreachPlay, refs: BreachView.Refs) -> Control {
        let column = Phosphor.vbox(separation: 3)
        column.addChild(node: title("YOUR RIG", ""))
        for spec in play.engine.rigSpecs(for: play.state) {
            column.addChild(node: row(spec, refs: refs, player: true))
            // Daemon slots belong to the chain breach; the region breach has none.
            if spec.label == "RAM" && play.state.board == nil {
                let slots = daemonSlots(play)
                refs.running = slots
                column.addChild(node: slots)
            }
        }
        let relics = play.content.rig.relicSlots
        column.addChild(node: rule())
        column.addChild(node: title("EXPANSION", "0/\(relics) SLOTS"))
        for _ in 0..<relics {
            column.addChild(node: slot("EMPTY SLOT", filled: false))
        }
        return Phosphor.panel(column)
    }

    static func server(_ play: BreachPlay, refs: BreachView.Refs) -> Control {
        let column = Phosphor.vbox(separation: 3)
        column.addChild(node: title("THE SERVER", ""))
        for spec in play.engine.serverPanel(play.state) {
            column.addChild(node: row(spec, refs: refs, player: false))
        }
        let hint = Phosphor.label("NMAP REVEALS ??. GOING DEEPER SHOWS MORE.", color: Phosphor.dim, size: 11)
        hint.autowrapMode = .wordSmart
        column.addChild(node: hint)
        let panel = Phosphor.panel(column)
        refs.properties = panel
        return panel
    }

    private static func title(_ text: String, _ right: String) -> Control {
        let line = Phosphor.hbox(separation: 8)
        line.addChild(node: Phosphor.label(text, color: Phosphor.bright, size: 18))
        line.addChild(node: Phosphor.spacer())
        line.addChild(node: Phosphor.label(right, color: Phosphor.dim, size: 12))
        return line
    }

    private static func row(_ spec: BreachSpec, refs: BreachView.Refs, player: Bool) -> Control {
        let line = Phosphor.hbox(separation: 8)
        let label = Phosphor.label(spec.label, color: Phosphor.dim, size: 12)
        label.customMinimumSize = Vector2(x: player ? 48 : 52, y: 0)
        line.addChild(node: label)
        let known = spec.value != nil
        let valueText = spec.value ?? "??"
        let value = Phosphor.label(valueText, color: known ? Phosphor.green : Phosphor.amber, size: size)
        value.clipText = true
        value.sizeFlagsHorizontal = .expandFill
        line.addChild(node: value)
        let effect = Phosphor.label(spec.effect, color: known ? Phosphor.bright : Phosphor.amber, size: 12)
        effect.horizontalAlignment = .right
        line.addChild(node: effect)
        let entry = Row(label: spec.label, value: value, effect: effect, valueText: valueText, effectText: spec.effect)
        if player { refs.rigRows.append(entry) } else { refs.serverRows.append(entry) }
        return line
    }

    /// RAM's slots: the daemons running, and the room left.
    private static func daemonSlots(_ play: BreachPlay) -> Control {
        let row = Phosphor.hbox(separation: 6)
        let daemons = play.state.daemons
        for index in 0..<play.content.ram {
            let text = daemons[safe: index].map { daemon in
                let name = play.content.card(daemon.cardID)?.name ?? daemon.cardID
                return name + (daemon.turnsLeft.map { " \($0)" } ?? "")
            }
            let box = slot(text ?? "EMPTY", filled: text != nil)
            box.sizeFlagsHorizontal = .expandFill
            row.addChild(node: box)
        }
        return row
    }

    private static func slot(_ text: String, filled: Bool) -> Control {
        let label = Phosphor.label(text, color: filled ? Phosphor.bright : Phosphor.dim, size: 11)
        label.horizontalAlignment = .center
        label.clipText = true
        let panel = Phosphor.panel(label)
        panel.addThemeStyleboxOverride(
            name: "panel",
            stylebox: Phosphor.box(
                fill: Phosphor.background, border: filled ? Phosphor.green : Phosphor.dim, padding: 3))
        return panel
    }

    private static func rule() -> Control {
        let line = ColorRect()
        line.color = Phosphor.dim
        line.customMinimumSize = Vector2(x: 0, y: 1)
        return line
    }
}
