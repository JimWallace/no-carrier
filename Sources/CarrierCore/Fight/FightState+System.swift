/// The machine as the terminal sees it during a fight: which services the
/// FIREWALL has given up, whose accounts the player holds, the words beside
/// each layer, and the files in view. All of it is derived from the state,
/// so it needs no event and draws nothing from the PRNG. The `services` and
/// `accounts` flags make parts of it rules.
extension FightState {
    public func layer(_ kind: LayerKind) -> SecurityLayer? {
        machine.layers.first { $0.kind == kind }
    }

    /// How many of `count` things a layer has given up: none at full HP,
    /// all once it is breached or when the machine has no such layer, and a
    /// share by damage in between, rounded down.
    public static func share(_ count: Int, of layer: SecurityLayer?) -> Int {
        guard let layer, layer.maxHP > 0, !layer.isBreached else { return count }
        return count * max(0, layer.maxHP - layer.hp) / layer.maxHP
    }

    public func terminal(content: ContentPack) -> OSTerminal? {
        content.osFamily(machine.osFamilyID)?.terminal
    }

    /// The services FIREWALL damage has opened, in the family's order.
    public func openServices(content: ContentPack) -> [String] {
        guard let services = terminal(content: content)?.services else { return [] }
        return Array(services.prefix(Self.share(services.count, of: layer(.firewall))))
    }

    /// The accounts the player holds. With the `accounts` flag, the ones
    /// taken; without it, a share of the users by AUTH damage.
    public func heldUsers(flags: FlagSet) -> [String] {
        if flags[.accounts] { return accounts }
        return Array(machine.users.prefix(Self.share(machine.users.count, of: layer(.auth))))
    }

    /// The account a card would go after next: the first user not held, or
    /// the last user when all are.
    public func targetUser(flags: FlagSet) -> String? {
        let held = heldUsers(flags: flags)
        return machine.users.first { !held.contains($0) } ?? machine.users.last
    }

    /// The words beside a layer (`OPEN 21,23`, `USER mwong`, `ROOT`), or nil
    /// when the OS family has none.
    public func readout(of kind: LayerKind, content: ContentPack, flags: FlagSet) -> String? {
        guard let terminal = terminal(content: content), let layer = layer(kind) else { return nil }
        switch kind {
        case .firewall:
            if layer.isBreached { return SystemWords.down }
            let open = openServices(content: content)
            if open.isEmpty { return SystemWords.filtered }
            return SystemWords.open + " " + open.map(OSTerminal.port(of:)).joined(separator: ",")
        case .auth:
            if layer.isBreached { return terminal.superuser }
            return heldUsers(flags: flags).last.map { SystemWords.user + " " + $0 } ?? terminal.login
        case .kernel:
            guard terminal.kernel.count == 3 else { return nil }
            if layer.isBreached { return terminal.kernel[2] }
            return layer.hp >= layer.maxHP ? terminal.kernel[0] : terminal.kernel[1]
        }
    }

    /// The files in view, in the machine's order: the system's own once
    /// FIREWALL is down, each held account's home, and everything once AUTH
    /// is breached.
    public func visibleFiles(content: ContentPack, flags: FlagSet) -> [String] {
        if layer(.auth)?.isBreached ?? true { return machine.filesystem }
        guard let family = content.osFamily(machine.osFamilyID) else { return [] }
        let fixedCount = min(family.filesystem.fixed.count, machine.filesystem.count)
        var files: [String] = []
        if layer(.firewall)?.isBreached ?? true {
            files += machine.filesystem.prefix(fixedCount)
        }
        let held = heldUsers(flags: flags)
        for (offset, user) in machine.users.enumerated() where held.contains(user) {
            let index = fixedCount + offset
            if machine.filesystem.indices.contains(index) { files.append(machine.filesystem[index]) }
        }
        return files
    }
}

/// The fixed words of the system readouts, shared by every frontend.
public enum SystemWords {
    public static let filtered = "FILTERED"
    public static let open = "OPEN"
    public static let down = "DOWN"
    public static let user = "USER"
    /// A flavor line's `{user}` on a machine with no users.
    public static let unknownUser = "OPERATOR"
}
