/// The two rig panels: what the player's rig and the server's hardware
/// say, and what each spec does to this breach. Words only: no rule reads
/// them.
extension BreachEngine {
    /// The player's rig, one line per part: `CPU M486DX2/66: 3 ENERGY`.
    public func rigSpecs() -> [BreachSpec] {
        content.rig.parts.map { part in
            BreachSpec(label: part.slot, value: part.name, effect: part.sets.map(effect(of:)) ?? "")
        }
    }

    /// The rig as `state` plays it: the region breach ramps its energy and
    /// keeps its hand.
    public func rigSpecs(for state: BreachState) -> [BreachSpec] {
        guard isRegionBreach(state), let regions = content.regions else { return rigSpecs() }
        return content.rig.parts.map { part in
            let effect: String
            switch part.sets {
            case .energy: effect = "ENERGY \(regions.startEnergy)-\(regions.maxEnergy)"
            case .handSize: effect = "HAND \(regions.openingHand) +\(regions.drawPerTurn)"
            case .some(let stat): effect = self.effect(of: stat)
            case nil: effect = ""
            }
            return BreachSpec(label: part.slot, value: part.name, effect: effect)
        }
    }

    private func effect(of stat: BreachRigStat) -> String {
        switch stat {
        case .energy: "\(content.energy) ENERGY"
        case .ram: "\(content.ram) " + (content.ram == 1 ? "DAEMON" : "DAEMONS")
        case .handSize: "HAND \(content.handSize)"
        }
    }

    /// The server's panel, top to bottom. Hardware the player has not
    /// reached yet, and hidden properties not yet revealed, have no value.
    public func serverPanel(_ state: BreachState) -> [BreachSpec] { serverSpecs(state).map(\.line) }

    /// Each line of the server's panel, with the hardware spec it shows.
    func serverSpecs(_ state: BreachState) -> [(line: BreachSpec, kind: BreachSpecKind?)] {
        let server = state.server
        let rig = server.rig
        func hardware(_ kind: BreachSpecKind, _ label: String, _ value: String?) -> (BreachSpec, BreachSpecKind?) {
            let shown = state.deepest >= content.serverRig.depth(of: kind) ? value : nil
            return (BreachSpec(label: label, value: shown), kind)
        }
        let os = server.tags.filter { $0.hasPrefix("os:") }
        let services = server.tags.filter { $0.hasPrefix("svc:") }
        let ways = services.count == 1 ? "1 WAY IN" : "\(services.count) WAYS IN"
        var lines: [(BreachSpec, BreachSpecKind?)] = []
        if rig != nil {
            lines += [hardware(.host, "HOST", rig?.host), hardware(.org, "ORG", rig?.org)]
        }
        lines.append((BreachSpec(label: "OS", value: server.name, effect: programs(needing: os)), nil))
        if let rig {
            lines += [
                hardware(.cpu, "CPU", rig.cpu), hardware(.ram, "RAM", "\(rig.ramMB) MB"),
                hardware(.line, "LINE", rig.line),
            ]
        }
        lines.append(
            (
                BreachSpec(
                    label: "PORTS", value: services.map { content.label(tag: $0) }.joined(separator: " "),
                    effect: ways), nil
            ))
        for kind in ["hash", "policy", "kernel"] {
            lines.append((property(kind, state), nil))
        }
        let every = content.role(server.roleID)?.sysopEvery ?? 1
        lines.append((BreachSpec(label: "SYSOP", value: Self.every(every)), nil))
        let owned = server.ownedNeighbours
        lines.append(
            (BreachSpec(label: "LINKS", value: "\(owned) OWNED", effect: owned > 0 ? "TRUST OPEN" : "NO TRUST"), nil))
        return lines.map { (line: $0.0, kind: $0.1) }
    }

    /// The hash, policy or kernel line: `??` while hidden.
    private func property(_ kind: String, _ state: BreachState) -> BreachSpec {
        let tag = state.server.tags.first { Self.kind(of: $0) == kind }
        let known = tag.flatMap { state.known.contains($0) ? $0 : nil }
        let label = kind.uppercased()
        if kind == "policy" {
            let password = content.password
            let effect =
                known != nil ? "PASSWORD \(state.passwordMax)" : "PASSWORD \(password.weak) OR \(password.strong)"
            return BreachSpec(label: label, value: known.map { content.label(tag: $0) }, effect: effect)
        }
        guard let known else { return BreachSpec(label: label, value: nil) }
        return BreachSpec(label: label, value: content.label(tag: known), effect: programs(needing: [known]))
    }

    /// The programs a property lets run: `TOKEN FORGE`, or `SUDO MISUSE +1`.
    private func programs(needing tags: [String]) -> String {
        let names = content.cards.filter { card in
            tags.contains { card.neededTags.contains($0) || card.oneOfTags.contains($0) }
        }
        .map(\.name)
        guard let first = names.first else { return "" }
        return names.count == 1 ? first : first + " +\(names.count - 1)"
    }

    /// `EVERY TURN`, `EVERY 2 TURNS`.
    static func every(_ turns: Int) -> String { turns <= 1 ? "EVERY TURN" : "EVERY \(turns) TURNS" }
}
