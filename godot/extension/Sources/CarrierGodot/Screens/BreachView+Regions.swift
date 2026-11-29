import CarrierCore
import SwiftGodot

/// The region breach (addendum 05) in the middle of the breach screen: the
/// connection window, then the server's three regions side by side, each
/// with its lock, what the server's properties do to it, what holding it
/// is worth and whether the sysop is coming for it; then JACK OUT and the
/// wire. The rigs, the feeds, the sysop and the hand are the breach's own.
extension BreachView {
    static func regions(_ play: BreachPlay, refs: Refs, input: @escaping (Input) -> Void) -> Control {
        let state = play.state
        let engine = play.engine
        let column = Phosphor.vbox(separation: 14)
        column.sizeFlagsHorizontal = .expandFill
        column.alignment = .center
        column.addChild(node: Phosphor.spacer())
        column.addChild(node: window(play, refs: refs))
        let row = Phosphor.hbox(separation: 10)
        row.alignment = .center
        for (index, region) in engine.regionList.enumerated() {
            let panel = regionPanel(play, index: index, region: region, refs: refs)
            row.addChild(node: panel)
        }
        column.addChild(node: row)
        if state.primed {
            column.addChild(node: Phosphor.label("SET UP: FIRE A PAYLOAD AT SYSTEM", color: Phosphor.bright, size: 16))
        }
        column.addChild(node: jackOut(play, refs: refs, input: input))
        column.addChild(node: Phosphor.spacer())
        column.addChild(node: AmbientView.wire(&refs.wireLines))
        return column
    }

    /// The window as a box per turn, this one lit, and the goal.
    private static func window(_ play: BreachPlay, refs: Refs) -> Control {
        let state = play.state
        let engine = play.engine
        let row = Phosphor.hbox(separation: 6)
        row.alignment = .center
        row.addChild(node: Phosphor.label("WINDOW", color: Phosphor.green, size: 16))
        for turn in 1...max(engine.window, 1) {
            let current = turn == state.turn
            let box = Phosphor.label("\(turn)", color: current ? Phosphor.background : Phosphor.green, size: 16)
            box.horizontalAlignment = .center
            box.customMinimumSize = Vector2(x: 28, y: 28)
            let fill = current ? Phosphor.bright : (turn < state.turn ? Phosphor.dim : Phosphor.background)
            box.addThemeStyleboxOverride(
                name: "normal", stylebox: Phosphor.box(fill: fill, border: Phosphor.green, padding: 2))
            row.addChild(node: box)
        }
        let held = engine.heldRegions(state).count
        let needed = play.content.regions?.hold ?? 0
        let goal = Phosphor.label(
            "  HOLD \(needed) OF \(engine.regionList.count) FOR ROOT: \(held) HELD",
            color: held >= needed ? Phosphor.bright : Phosphor.amber, size: 18)
        row.addChild(node: goal)
        refs.window = row
        return row
    }

    private static func regionPanel(
        _ play: BreachPlay, index: Int, region: BreachRegionDefinition, refs: Refs
    ) -> Control {
        let state = play.state
        let engine = play.engine
        let held = engine.holds(index, in: state)
        let box = Phosphor.vbox(separation: 6)
        let title = Phosphor.label(region.name, color: held ? Phosphor.background : Phosphor.bright, size: 24)
        title.horizontalAlignment = .center
        box.addChild(node: title)
        let depth = play.content.accessDefinition(region.access)?.depth ?? 0
        let prize = play.content.prize(atDepth: depth)?.name ?? ""
        box.addChild(node: centred("HOLD FOR " + prize, color: held ? Phosphor.background : Phosphor.dim, size: 13))
        box.addChild(
            node: centred(rule(play, region: region), color: held ? Phosphor.background : Phosphor.green, size: 14))

        let bar = ProgressBar()
        let full = state.regionMax?[safe: index] ?? 1
        let left = held ? 0 : (state.regionLeft?[safe: index] ?? 0)
        bar.maxValue = Double(max(full, 1))
        bar.value = Double(left)
        bar.showPercentage = false
        bar.customMinimumSize = Vector2(x: 200, y: 22)
        bar.addThemeStyleboxOverride(name: "fill", stylebox: Phosphor.box(fill: Phosphor.amber, border: Phosphor.amber))
        bar.addThemeStyleboxOverride(
            name: "background", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.dim))
        let unknown = region.isPassword && engine.passwordLeft(state) == nil && !held
        if unknown { bar.modulate = Color(r: 1, g: 1, b: 1, a: 0.35) }
        box.addChild(node: bar)
        let lock = held ? "LOCK BROKEN" : (unknown ? "LOCK ??" : "LOCK \(left)/\(full)")
        box.addChild(node: centred(lock, color: held ? Phosphor.background : Phosphor.amber, size: 16))

        let status = Phosphor.label(held ? "HELD" : "LOCKED", color: held ? Phosphor.bright : Phosphor.dim, size: 20)
        status.horizontalAlignment = .center
        status.addThemeStyleboxOverride(
            name: "normal",
            stylebox: Phosphor.box(
                fill: held ? Phosphor.background : Phosphor.panel, border: Phosphor.green, padding: 3))
        box.addChild(node: status)
        if let plan = state.sysopPlan, engine.region(hitBy: plan) == index {
            let threat = Phosphor.label(
                "SYSOP: \(plan.label)\n\(BreachEngine.when(turns: state.sysopIn))",
                color: state.sysopIn == 0 ? Phosphor.red : Phosphor.amber, size: 13)
            threat.horizontalAlignment = .center
            threat.autowrapMode = .wordSmart
            // A dark plate, so the warning reads on a held (lit) panel too.
            threat.addThemeStyleboxOverride(
                name: "normal", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.red, padding: 3))
            box.addChild(node: threat)
        }
        let panel = PanelContainer()
        panel.customMinimumSize = Vector2(x: 236, y: 250)
        panel.addThemeStyleboxOverride(
            name: "panel",
            stylebox: Phosphor.box(
                fill: held ? Phosphor.bright : Phosphor.panel, border: held ? Phosphor.bright : Phosphor.green,
                width: 2, padding: 10))
        panel.addChild(node: box)
        refs.regions.append((region.name, panel, bar))
        refs.stages.append((depth, panel))
        if region.isPassword {
            refs.password = bar
        }
        return panel
    }

    /// The server's properties of the kind this region shows, as far as
    /// known: `PORTS FTP SMB`, `WEAK POLICY`, `KERNEL ??`.
    private static func rule(_ play: BreachPlay, region: BreachRegionDefinition) -> String {
        guard let kind = region.shows else { return "" }
        let known = play.state.known.filter { BreachEngine.kind(of: $0) == kind }.map { play.content.label(tag: $0) }
        let name = region.showsName ?? kind.uppercased()
        if known.isEmpty { return name + " ??" }
        return kind == "svc" ? name + ": " + known.joined(separator: " ") : known.joined(separator: " ")
    }

    private static func centred(_ text: String, color: Color, size: Int32) -> Label {
        let label = Phosphor.label(text, color: color, size: size)
        label.horizontalAlignment = .center
        label.autowrapMode = .wordSmart
        return label
    }
}
