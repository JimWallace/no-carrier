/// The player's rig on the breach screen (`breach.json`, `rig`): one part
/// per slot, each showing the number of the breach rules it stands for, and
/// the expansion slots that hold relics. It is the player's relic bar.
/// The fight's `Rig` (`tuning.json`) is the same rig in the older mode;
/// the two become one when the fight and the breach merge (decisions.md,
/// "The two rigs"). Its CPU and modem name parts of `hardware.json`.
public struct BreachRig: Codable, Sendable, Equatable {
    public var parts: [BreachRigPart]
    /// Expansion slots: one relic each.
    public var relicSlots: Int
}

/// One part of the rig: `CPU M486DX2/66`, which stands for the energy.
public struct BreachRigPart: Codable, Sendable, Equatable {
    public var slot: String
    public var name: String
    /// The number it stands for; none for a part that only explains.
    public var sets: BreachRigStat?
}

/// A number of the breach rules a rig part stands for.
public enum BreachRigStat: String, Codable, Sendable, Equatable {
    case energy, ram, handSize
    /// The deck: in the region breach, the cards left in it.
    case deck
}

/// How a server's hardware is drawn and when the player learns it
/// (`breach.json`, `serverRig`). The hardware only explains for now: no
/// rule reads it.
public struct BreachServerRigTables: Codable, Sendable, Equatable {
    public var roles: [BreachRoleRig]
    /// The depth at which each spec of the server's hardware shows.
    public var reveal: [BreachSpecReveal]

    public func role(_ id: String) -> BreachRoleRig? { roles.first { $0.role == id } }
    /// The depth at which `spec` shows: at once when the table is silent.
    public func depth(of spec: BreachSpecKind) -> Int { reveal.first { $0.spec == spec }?.depth ?? 0 }
}

/// The hardware a role's servers draw from: which kinds of org own them
/// (`orgs.json` ids), their memory and their lines.
public struct BreachRoleRig: Codable, Sendable, Equatable {
    public var role: String
    public var orgs: [String]
    public var ramMB: [Int]
    public var lines: [String]
}

public struct BreachSpecReveal: Codable, Sendable, Equatable {
    public var spec: BreachSpecKind
    public var depth: Int
}

/// A spec of the server's hardware, which shows at some depth.
public enum BreachSpecKind: String, Codable, Sendable, Equatable {
    case host, org, cpu, ram, line
}
