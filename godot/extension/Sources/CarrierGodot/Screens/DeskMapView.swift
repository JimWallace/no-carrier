import CarrierCore
import SwiftGodot

/// The contract's map as a planning desk at night (decisions.md, "The map
/// is a planning desk"): the subnet is a dot-matrix printout with your notes
/// on it, the contract is a fax, a clock counts the ticks, a police scanner
/// shows the Alert, and sticky notes hold the rest. Click a node on the
/// printout to dial in. Every mark is drawn from the state; the desk holds
/// no rule.
enum DeskMapView {
    static var screen: Vector2 { Vector2(x: 1440, y: 900) }

    static func make(_ session: ContractSession, send: @escaping (ContractAction) -> Void) -> Control {
        let state = session.state
        let root = Control()
        root.setAnchorsAndOffsetsPreset(.fullRect)
        root.customMinimumSize = screen
        root.clipContents = true
        root.theme = Desk.theme()

        let wood = ColorRect()
        wood.color = Desk.wood
        wood.setAnchorsAndOffsetsPreset(.fullRect)
        wood.mouseFilter = .ignore
        root.addChild(node: wood)
        let grain = Desk.picture(
            Desk.gradient(
                [
                    (0, Color(r: 0, g: 0, b: 0, a: 0.12)), (0.4, Color(r: 1, g: 1, b: 1, a: 0.02)),
                    (1, Color(r: 0, g: 0, b: 0, a: 0.08)),
                ],
                radial: false, repeating: true, to: Vector2(x: 0.012, y: 0.0005)))
        grain.setAnchorsAndOffsetsPreset(.fullRect)
        root.addChild(node: grain)
        let lamp = Desk.picture(
            Desk.gradient(
                [
                    (0, Color(r: Desk.lamp.red, g: Desk.lamp.green, b: Desk.lamp.blue, a: 0.42)),
                    (1, Color(r: Desk.lamp.red, g: Desk.lamp.green, b: Desk.lamp.blue, a: 0)),
                ],
                radial: true))
        Desk.place(lamp, at: Vector2(x: -40, y: -380), size: Vector2(x: 1900, y: 1400))
        root.addChild(node: lamp)

        let title = Desk.label(state.network.orgName, font: Desk.font(.felt), size: 30, color: Desk.cream)
        title.setPosition(Vector2(x: 30, y: 18))
        root.addChild(node: title)
        let hint = Desk.label(
            "click a node: dial in, scan it (?) or hold it (!) · hover for your notes", font: Desk.font(.hand),
            size: 24, color: Desk.cream)
        hint.setPosition(Vector2(x: 34, y: 64))
        root.addChild(node: hint)

        root.addChild(node: printout(session, send: send))
        root.addChild(node: fax(session))
        root.addChild(node: clock(state))
        if state.rules.isOn(.alert) { root.addChild(node: scanner(state)) }
        root.addChild(node: statusNote(session))
        root.addChild(node: sysopNote(session))
        root.addChild(node: printerTape(session.log))

        let wait = Desk.tag("let a tick pass (WAIT)", fill: Desk.cream) { send(.wait) }
        Desk.place(wait, at: Vector2(x: 1150, y: 700), size: Vector2(x: 250, y: 56), degrees: -2)
        root.addChild(node: wait)
        let hangUp = Desk.tag("hang up (JACK OUT)", fill: Desk.sticky) { send(.jackOut) }
        Desk.place(hangUp, at: Vector2(x: 1160, y: 774), size: Vector2(x: 240, y: 56), degrees: 2)
        root.addChild(node: hangUp)

        let vignette = Desk.picture(
            Desk.gradient(
                [
                    (0, Color(r: 0, g: 0, b: 0, a: 0)), (0.6, Color(r: 0, g: 0, b: 0, a: 0)),
                    (1, Color(r: 0, g: 0, b: 0, a: 0.7)),
                ], radial: true))
        Desk.place(vignette, at: Vector2(x: -260, y: -200), size: Vector2(x: 1960, y: 1300))
        root.addChild(node: vignette)
        return root
    }

    // MARK: - The printout

    static var paperSize: Vector2 { Vector2(x: 780, y: 640) }
    static var boxSize: Vector2 { Vector2(x: 124, y: 62) }

    private static func printout(_ session: ContractSession, send: @escaping (ContractAction) -> Void) -> Control {
        let state = session.state
        let paper = Panel()
        paper.addThemeStyleboxOverride(name: "panel", stylebox: Desk.sheet(Desk.paper, shadow: 22))
        Desk.place(paper, at: paperOrigin, size: paperSize, degrees: -1.2)
        // Green bars and the tractor-feed holes of continuous paper.
        var y: Float = 36
        while y < paperSize.y {
            let bar = ColorRect()
            bar.color = Desk.paperBar
            bar.mouseFilter = .ignore
            bar.setPosition(Vector2(x: 34, y: y))
            bar.setSize(Vector2(x: paperSize.x - 68, y: min(36, paperSize.y - y)))
            paper.addChild(node: bar)
            y += 72
        }
        for side in [Float(17), paperSize.x - 17] {
            var holeY: Float = 18
            while holeY < paperSize.y {
                let hole = Desk.panel(Desk.woodDark, radius: 7, shadow: 0)
                hole.setPosition(Vector2(x: side - 7, y: holeY - 7))
                hole.setSize(Vector2(x: 14, y: 14))
                paper.addChild(node: hole)
                holeY += 36
            }
        }
        let header = Desk.label(
            "\(state.network.orgName) - NETWORK MAP - SEED \(Seed.display(state.seed))", font: Desk.printer(), size: 14,
            color: Desk.ink)
        header.setPosition(Vector2(x: 52, y: 10))
        paper.addChild(node: header)

        let nodes = state.network.nodes
        func center(_ node: NetworkNode) -> Vector2 { point(of: node, in: state.network) }
        for link in state.network.links where link.count == 2 {
            let a = nodes[link[0]]
            let b = nodes[link[1]]
            guard a.visibility != .hidden, b.visibility != .hidden else { continue }
            let line = Line2D()
            line.addPoint(position: center(a))
            line.addPoint(position: center(b))
            line.width = 2
            line.defaultColor = Desk.ink
            paper.addChild(node: line)
        }
        let attackable = Set(state.network.attackable)
        for node in nodes where node.visibility != .hidden {
            let box = nodeBox(node, session: session, attackable: attackable.contains(node.index))
            box.setPosition(center(node) - boxSize / 2)
            box.setSize(boxSize)
            let index = node.index
            if attackable.contains(index) {
                box.pressed.connect { send(.attack(node: index)) }
            } else if node.isFoothold && node.contested {
                box.pressed.connect { send(.reinforce(node: index)) }
            } else if node.visibility == .detected {
                box.pressed.connect { send(.scan(node: index)) }
            }
            paper.addChild(node: box)
            for mark in notes(on: node, session: session, at: center(node)) { paper.addChild(node: mark) }
        }
        return paper
    }

    static var paperOrigin: Vector2 { Vector2(x: 330, y: 92) }

    /// Where a node's box sits on the printout. `screenPoint` adds the
    /// printout's place on the desk, for the dial-in zoom.
    static func point(of node: NetworkNode, in network: Network) -> Vector2 {
        let columns = Float((network.nodes.map(\.column).max() ?? 0) + 1)
        let rows = Float((network.nodes.map(\.row).max() ?? 0) + 1)
        let origin = Vector2(x: 56, y: 60)
        let area = Vector2(x: paperSize.x - 112, y: paperSize.y - 110)
        let cell = Vector2(x: area.x / columns, y: area.y / rows)
        return origin + Vector2(x: (Float(node.column) + 0.5) * cell.x, y: (Float(node.row) + 0.5) * cell.y)
    }

    static func screenPoint(of node: Int, in network: Network) -> Vector2 {
        guard network.nodes.indices.contains(node) else { return screen / 2 }
        return paperOrigin + point(of: network.nodes[node], in: network)
    }

    /// A printed box: the number and type, then the hostname. A node you
    /// can dial is inked heavier; hovering it is the highlighter.
    private static func nodeBox(_ node: NetworkNode, session: ContractSession, attackable: Bool) -> Button {
        let scanned = node.visibility == .scanned
        let button = Button()
        let host = String(node.machine.hostname.split(separator: ".").first ?? "")
        button.text = scanned ? "\(node.index) \(node.type.label)\n\(host)" : "\(node.index) ???\n??????"
        button.alignment = .left
        button.addThemeFontOverride(name: "font", font: Desk.printer())
        button.addThemeFontSizeOverride(name: "font_size", fontSize: 16)
        for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"] {
            button.addThemeColorOverride(name: StringName(state), color: Desk.ink)
        }
        let fill = node.owner == .player ? Color(r: 0.80, g: 0.88, b: 0.98, a: 1) : Desk.paper
        let border = attackable ? Desk.pen : Desk.ink
        let width: Int32 = attackable ? 4 : 2
        func style(_ fill: Color) -> StyleBoxFlat {
            let box = StyleBoxFlat()
            box.bgColor = fill
            box.borderColor = border
            box.setBorderWidthAll(width: width)
            box.setContentMarginAll(offset: 8)
            return box
        }
        button.addThemeStyleboxOverride(name: "normal", stylebox: style(fill))
        button.addThemeStyleboxOverride(name: "hover", stylebox: style(Desk.highlighter))
        button.addThemeStyleboxOverride(name: "pressed", stylebox: style(Desk.highlighter))
        button.addThemeStyleboxOverride(name: "focus", stylebox: StyleBoxEmpty())
        button.tooltipText = NodeView.model(node, session: session, attackable: attackable).tooltip
        return button
    }

    /// Your notes round a node, from what you know: who holds it, its ICE
    /// once scanned, the target circled, ROOT circled when it is the goal.
    private static func notes(on node: NetworkNode, session: ContractSession, at center: Vector2) -> [CanvasItem] {
        let state = session.state
        var marks: [CanvasItem] = []
        func note(
            _ text: String, _ offset: Vector2, color: Color = Desk.pen, size: Int32 = 22, face: Desk.Face = .hand,
            degrees: Double = -4, width: Float? = nil
        ) {
            let label = Desk.label(text, font: Desk.font(face), size: size, color: color)
            label.setPosition(center + offset)
            if let width {
                label.autowrapMode = .wordSmart
                label.customMinimumSize = Vector2(x: width, y: 0)
                label.setSize(Vector2(x: width, y: 0))
            }
            label.rotation = degrees * Double.pi / 180
            marks.append(label)
        }
        let below = Vector2(x: -boxSize.x / 2, y: boxSize.y / 2 + 2)
        switch node.owner {
        case .player:
            note("ours", Vector2(x: boxSize.x / 2 - 18, y: -boxSize.y / 2 - 30), degrees: -10)
        case .sysop:
            note(
                "SYSOP", Vector2(x: -boxSize.x / 2 - 8, y: -boxSize.y / 2 - 26), color: Desk.marker, size: 18,
                face: .felt, degrees: 8)
        case .neutral:
            break
        }
        if node.contested {
            note("!", Vector2(x: -boxSize.x / 2 - 24, y: -26), color: Desk.marker, size: 40, face: .felt, degrees: 0)
        }
        if node.visibility == .detected {
            note("?", Vector2(x: boxSize.x / 2 + 4, y: -30), color: Desk.pencil, size: 44, degrees: 6)
        } else if node.owner != .player {
            let ice = node.machine.ice.map { session.content.iceDefinition($0)?.name ?? $0 }
            note(
                ice.isEmpty ? "no ICE" : twoPerLine(ice).lowercased(), below, size: 19, degrees: -2)
        }
        if node.accessed && node.owner != .player {
            note("way in", Vector2(x: -boxSize.x / 2 - 4, y: -boxSize.y / 2 - 30), degrees: -6)
        }
        let isTarget = node.index == state.targetNode && !state.hasFile && node.visibility == .scanned
        let isGoal = state.objective.win == .captureRoot && node.type == .root && node.visibility == .scanned
        if isTarget || isGoal {
            let loop = Desk.loop(
                around: center, radius: Vector2(x: boxSize.x * 0.68, y: boxSize.y * 0.9), color: Desk.marker)
            marks.append(loop)
            note(
                isTarget ? "THE FILE \(state.fileMB)MB" : "TAKE THIS",
                Vector2(x: -boxSize.x / 2 + 24, y: -boxSize.y - 34),
                color: Desk.marker, size: 20, face: .felt, degrees: -6)
        }
        return marks
    }

    /// `a + b` on a line, a third name on the next: notes stay near their box.
    static func twoPerLine(_ names: [String]) -> String {
        stride(from: 0, to: names.count, by: 2).map { names[$0..<min($0 + 2, names.count)].joined(separator: " + ") }
            .joined(separator: " +\n")
    }

    // MARK: - The props

    /// The contract, typed on a fax.
    private static func fax(_ session: ContractSession) -> Control {
        let state = session.state
        let sheet = Panel()
        sheet.addThemeStyleboxOverride(name: "panel", stylebox: Desk.sheet(Desk.fax, shadow: 18))
        Desk.place(sheet, at: Vector2(x: 26, y: 132), size: Vector2(x: 290, y: 560), degrees: 3)
        let type = Desk.font(.typewriter)
        var lines: [(String, Int32, Color)] = [
            ("FAX  \(time(state.tick))  P.1/1", 13, Desk.pencil),
            ("CONTRACT", 26, Desk.ink),
            ("JOB", 13, Desk.pencil),
            (state.objective.name, 18, Desk.ink),
        ]
        switch state.objective.win {
        case .exfiltrate:
            let target = state.targetNode.map { state.network.nodes[$0] }
            let known = target.map { $0.visibility == .scanned } ?? false
            let place = known ? (target?.machine.hostname ?? "-") : "somewhere inside"
            lines += [
                ("TARGET", 13, Desk.pencil), ("one file, \(state.fileMB)MB\non \(place)", 17, Desk.ink),
                ("TERMS", 13, Desk.pencil), ("Copy it.\nJack out with it.\nThe quieter, the better.", 17, Desk.ink),
            ]
            let alerts: [AlertState] = state.rules.isOn(.alert) ? [.dormant, .suspicious, .active] : [.dormant]
            lines.append(("PAY", 13, Desk.pencil))
            for alert in alerts {
                lines.append(("\(alert.label): \(PayoutTier.at(alert).label.lowercased())", 14, Desk.ink))
            }
        case .captureRoot:
            lines += [("TERMS", 13, Desk.pencil), ("Take ROOT.\nThe contract ends\nthe moment you do.", 17, Desk.ink)]
        }
        let column = VBoxContainer()
        column.addThemeConstantOverride(name: "separation", constant: 4)
        column.setPosition(Vector2(x: 22, y: 18))
        column.setSize(Vector2(x: 250, y: 520))
        for (text, size, color) in lines {
            let label = Desk.label(text, font: type, size: size, color: color)
            label.autowrapMode = .wordSmart
            label.customMinimumSize = Vector2(x: 246, y: 0)
            column.addChild(node: label)
        }
        sheet.addChild(node: column)
        let stamp = Desk.label("ACCEPTED", font: type, size: 22, color: Desk.marker)
        stamp.setPosition(Vector2(x: 130, y: 488))
        stamp.rotation = -0.24
        sheet.addChild(node: stamp)
        if state.hasFile {
            let got = Desk.label("GOT IT. NOW JACK OUT", font: Desk.font(.felt), size: 18, color: Desk.marker)
            got.setPosition(Vector2(x: 18, y: 440))
            got.rotation = -0.08
            sheet.addChild(node: got)
        }
        return sheet
    }

    /// 02:00 at the first tick, a quarter of an hour a tick.
    static func time(_ tick: Int) -> String {
        let minutes = 120 + max(0, tick - 1) * 15
        let hour = (minutes / 60) % 24
        let minute = minutes % 60
        return "\(hour < 10 ? "0" : "")\(hour):\(minute < 10 ? "0" : "")\(minute)"
    }

    private static func clock(_ state: ContractState) -> Control {
        let body = Desk.panel(Desk.plastic, radius: 8, shadow: 14)
        Desk.place(body, at: Vector2(x: 1216, y: 52), size: Vector2(x: 180, y: 78))
        let face = Desk.label(time(state.tick), font: Desk.mono(), size: 48, color: Desk.led)
        face.horizontalAlignment = .center
        face.setPosition(Vector2(x: 0, y: 6))
        face.setSize(Vector2(x: 180, y: 66))
        body.addChild(node: face)
        let caption = Desk.label("tick \(state.tick)", font: Desk.font(.hand), size: 22, color: Desk.cream)
        caption.setPosition(Vector2(x: 60, y: 82))
        body.addChild(node: caption)
        return body
    }

    /// A police scanner: ten lights for the Alert, coloured by its state.
    private static func scanner(_ state: ContractState) -> Control {
        let body = Desk.panel(Desk.plastic, radius: 10, shadow: 14)
        Desk.place(body, at: Vector2(x: 1206, y: 192), size: Vector2(x: 200, y: 132))
        let mono = Desk.mono()
        let title = Desk.label(
            "POLICE BAND · ALERT", font: mono, size: 12, color: Color(r: 0.62, g: 0.62, b: 0.62, a: 1))
        title.setPosition(Vector2(x: 14, y: 10))
        body.addChild(node: title)
        let max = state.rules.tuning.network.alert.max
        let lit = max > 0 ? (state.alert * 10 + max - 1) / max : 0
        let on: Color =
            switch state.alertState {
            case .dormant: Desk.ledGreen
            case .suspicious: Desk.ledAmber
            case .active: Desk.led
            }
        for index in 0..<10 {
            let light = Desk.panel(index < lit ? on : Desk.ledOff, radius: 2, shadow: 0)
            light.setPosition(Vector2(x: 14 + Float(index) * 17.5, y: 38))
            light.setSize(Vector2(x: 13, y: 34))
            body.addChild(node: light)
        }
        let status = Desk.label("\(state.alertState.label)  \(state.alert)/\(max)", font: mono, size: 15, color: on)
        status.setPosition(Vector2(x: 14, y: 90))
        body.addChild(node: status)
        return body
    }

    private static func sticky(
        _ text: String, at position: Vector2, width: Float, degrees: Double, tooltip: String = ""
    ) -> Control {
        let note = Desk.panel(Desk.sticky, shadow: 12)
        if !tooltip.isEmpty {
            note.mouseFilter = .stop
            note.tooltipText = tooltip
        }
        let label = Desk.label(text, font: Desk.font(.hand), size: 27, color: Desk.pen)
        label.setPosition(Vector2(x: 16, y: 10))
        label.customMinimumSize = Vector2(x: width - 32, y: 0)
        label.autowrapMode = .wordSmart
        note.addChild(node: label)
        // A letter of this hand is about 11 pixels wide.
        let perLine = max(1, Int(width - 32) / 11)
        let lines = Float(text.split(separator: "\n").reduce(0) { $0 + max(1, ($1.count + perLine - 1) / perLine) })
        Desk.place(note, at: position, size: Vector2(x: width, y: 30 + 30 * lines), degrees: degrees)
        return note
    }

    /// Trace, integrity and the deck; hover it for the cards.
    private static func statusNote(_ session: ContractSession) -> Control {
        let state = session.state
        let tuning = state.rules.tuning
        var cards: [(id: String, count: Int)] = []
        for id in state.deck {
            if let index = cards.firstIndex(where: { $0.id == id }) {
                cards[index].count += 1
            } else {
                cards.append((id, 1))
            }
        }
        let deck = cards.compactMap { entry -> String? in
            guard let card = session.content.card(entry.id)?.under(state.rules.flags) else { return nil }
            return "\(entry.count)x \(card.name)  \(card.headline)"
        }
        return sticky(
            "trace \(state.trace) / \(tuning.trace.max)\nintegrity \(state.integrity) / \(state.rig.maxIntegrity)\ndeck \(state.deck.count) / \(state.storage)",
            at: Vector2(x: 1180, y: 372), width: 210, degrees: -4,
            tooltip: (["YOUR DECK \(state.deck.count)/\(state.storage)"] + deck).joined(separator: "\n"))
    }

    private static func sysopNote(_ session: ContractSession) -> Control {
        let state = session.state
        let next =
            state.sysopIntent.map { $0.label(content: session.content).lowercased() }
            ?? (state.alertState == .dormant ? "asleep" : "nothing yet")
        return sticky("sysop next:\n\(next)", at: Vector2(x: 40, y: 714), width: 250, degrees: 3)
    }

    /// The last lines of the log, on a strip of printer paper.
    private static func printerTape(_ log: [String]) -> Control {
        let strip = Desk.panel(Desk.paper, shadow: 10)
        Desk.place(strip, at: Vector2(x: 360, y: 760), size: Vector2(x: 740, y: 96), degrees: -0.6)
        let text = Desk.label(log.suffix(3).joined(separator: "\n"), font: Desk.printer(), size: 16, color: Desk.ink)
        text.setPosition(Vector2(x: 18, y: 12))
        strip.addChild(node: text)
        return strip
    }
}
