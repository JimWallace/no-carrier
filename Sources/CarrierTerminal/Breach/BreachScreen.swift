import CarrierCore

/// One frame of a breach in 40 columns: the server and what is known of it,
/// the alarm, the chain and the prize, the sysop's plan, the log and the
/// hand.
package struct BreachScreen {
    package let session: BreachSession
    package let style: Phosphor
    package let screenRows: Int

    private var state: BreachState { session.state }
    private var engine: BreachEngine { session.engine }
    private var content: BreachContent { engine.content }
    private let rule = String(repeating: "-", count: Columns.textWidth)

    package init(session: BreachSession, style: Phosphor, screenRows: Int = 24) {
        self.session = session
        self.style = style
        self.screenRows = screenRows
    }

    package func lines(prompt: String?) -> [String] {
        let top = header() + [rule]
        var bottom = [rule] + hand()
        if let prompt { bottom.append(">" + prompt + style.blink("_")) }
        let rows = max(3, screenRows - top.count - bottom.count)
        let shown = session.log.suffix(rows)
        return top + shown + Array(repeating: "", count: max(0, rows - shown.count)) + bottom
    }

    private func header() -> [String] {
        let role = content.role(state.server.roleID)?.name ?? ""
        var lines = [style.inverse(Columns.spread("\(role): \(state.server.name)", "TURN \(state.turn)"))]
        lines.append("ALARM " + Columns.bar(state.alarm, of: content.alarm.max, cells: 20) + " \(state.alarm)")
        let depth = engine.depth(state)
        let stages = content.prizes.map { prize in
            prize.depth <= depth ? style.bright("[\(prize.name)]") : " \(prize.name) "
        }
        lines += Columns.wrap(stages.joined(separator: ">"), indent: " ")
        let have = state.access.map { content.label(access: $0) }
        lines += Columns.wrap(
            "HAVE: " + (have.isEmpty ? "NOTHING YET" : have.joined(separator: ", ")), indent: "      ")
        if !state.access.contains("login") {
            let left = engine.passwordLeft(state).map { "\($0)/\(state.passwordMax)" } ?? "?? (POLICY UNKNOWN)"
            lines.append("PASSWORD " + left + (state.primed ? "  SET UP" : ""))
        } else if state.primed {
            lines.append("SET UP: FIRE A PAYLOAD THIS TURN")
        }
        if !state.daemons.isEmpty {
            let running = state.daemons.map { engine.content.card($0.cardID)?.name ?? $0.cardID }
            lines += Columns.wrap("RUNNING: " + running.joined(separator: ", "), indent: "         ")
        }
        let prize = engine.prize(of: state)
        let banked = state.banked.contains(prize?.depth ?? -1) ? " (BANKED)" : ""
        lines.append("J NOW: " + (prize.map { $0.name + banked } ?? "NOTHING"))
        if let plan = state.sysopPlan {
            let when = BreachEngine.when(turns: state.sysopIn)
            lines += Columns.wrap("SYSOP \(plan.label) \(when)", indent: "      ")
        }
        if let host = engine.serverPanel(state).first(where: { $0.label == "HOST" })?.value {
            lines.append("HOST: " + host)
        }
        lines += Columns.wrap("KNOWN: " + engine.describe(state).joined(separator: ", "), indent: "       ")
        return lines
    }

    private func hand() -> [String] {
        var lines = [
            "ENERGY \(state.energy)/\(content.energy)  DRAW \(state.drawPile.count)  DISCARD \(state.discardPile.count)"
        ]
        for (index, instance) in state.hand.enumerated() {
            guard let card = content.card(instance.cardID) else { continue }
            let refusal = engine.refusal(card, in: state).map { " [\($0.label)]" } ?? ""
            let head = "\(index + 1) \(card.name) \(card.cost)EN L\(card.loud)\(refusal)"
            lines.append(refusal.isEmpty ? head : style.dim(head))
            lines += Columns.wrap("  " + engine.rules(card), indent: "  ")
        }
        return lines
    }
}
