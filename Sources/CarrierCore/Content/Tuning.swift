/// Every tuning number (`tuning.json`). Nothing in Swift repeats one.
public struct Tuning: Codable, Sendable, Equatable {
    public var rig: RigTuning
    public var trace: TraceTuning
    /// The damage multiplier for a tag the OS is weak to, as a percent.
    public var weakPercent: Int
    /// The damage multiplier for a tag the OS resists, as a percent.
    public var resistPercent: Int
    /// The `accounts` flag's numbers.
    public var accounts: AccountTuning
    public var starterDeck: [String]
    public var roles: RoleTable
    public var ice: ICETuning
    public var cpuTiers: [CPUTierTuning]
    public var filesystem: FilesystemTuning
    public var sandbox: SandboxTuning
    public var network: NetworkTuning

    /// The tier entry for a CPU tier, or nil when the table has none.
    public func cpuTier(_ tier: Int) -> CPUTierTuning? {
        cpuTiers.first { $0.tier == tier }
    }
}

/// User accounts taken in a fight (the `accounts` flag).
public struct AccountTuning: Codable, Sendable, Equatable {
    /// Extra damage per account held, for each exploit hit on AUTH.
    public var authBonus: Int
}

/// The player's starting cyberdeck (kickoff §5).
public struct RigTuning: Codable, Sendable, Equatable {
    public var cycles: Int
    public var ram: Int
    public var storage: Int
    public var bandwidth: Int
    public var integrity: Int
    public var handSize: Int
    public var maxHandSize: Int
}

public struct TraceTuning: Codable, Sendable, Equatable {
    /// Trace at or above this ends the contract: NO CARRIER.
    public var max: Int
    /// What LOGOUT costs.
    public var logout: Int
}

public struct RoleTable: Codable, Sendable, Equatable {
    public var neutral: RoleTuning
    public var sysop: RoleTuning
    public var root: RoleTuning

    public subscript(role: NodeRole) -> RoleTuning {
        switch role {
        case .neutral: neutral
        case .sysop: sysop
        case .root: root
        }
    }
}

/// How machines of one role are generated.
public struct RoleTuning: Codable, Sendable, Equatable {
    public var osFamilies: [String]
    public var ramMB: [Int]
    public var modems: [String]
    public var firewall: HPRange
    public var auth: HPRange
    public var kernel: HPRange?
    public var icePool: [String]
    /// ICE every machine of this role runs first (ROOT: THE OPERATOR). The
    /// rest of its ICE count comes from `icePool`.
    public var requiredICE: [String]

    private enum CodingKeys: String, CodingKey {
        case osFamilies, ramMB, modems, firewall, auth, kernel, icePool, requiredICE
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        osFamilies = try container.decode([String].self, forKey: .osFamilies)
        ramMB = try container.decode([Int].self, forKey: .ramMB)
        modems = try container.decode([String].self, forKey: .modems)
        firewall = try container.decode(HPRange.self, forKey: .firewall)
        auth = try container.decode(HPRange.self, forKey: .auth)
        kernel = try container.decodeIfPresent(HPRange.self, forKey: .kernel)
        icePool = try container.decode([String].self, forKey: .icePool)
        requiredICE = try container.decodeIfPresent([String].self, forKey: .requiredICE) ?? []
    }
}

public struct HPRange: Codable, Sendable, Equatable {
    public var min: Int
    public var max: Int
}

public struct ICETuning: Codable, Sendable, Equatable {
    /// ICE programs = base + RAM / ramPerExtra, at most max (kickoff §6).
    public var base: Int
    public var ramPerExtra: Int
    public var max: Int
    /// Each layer gets one extra HP per this many MB of RAM.
    public var ramPerLayerHP: Int
}

/// What a CPU tier does to the machine's ICE.
public struct CPUTierTuning: Codable, Sendable, Equatable {
    public var tier: Int
    /// How many pattern steps each ICE program carries out per turn.
    public var intentsPerTurn: Int
    /// Added to every ATTACK intent ("stronger ICE").
    public var attackBonus: Int
}

/// The sandbox fight (a fight with no contract around it). A contract gets PAYLOAD from VIRUS nodes;
/// the sandbox has no network, so it hands some out.
public struct SandboxTuning: Codable, Sendable, Equatable {
    /// The card the sandbox hands out for the KERNEL.
    public var payloadCard: String
    /// How many of `payloadCard` join the starter deck against a machine
    /// with a KERNEL layer.
    public var payloadVersusKernel: Int
}

public struct FilesystemTuning: Codable, Sendable, Equatable {
    public var homes: HPRange
    public var orgFiles: HPRange
}
