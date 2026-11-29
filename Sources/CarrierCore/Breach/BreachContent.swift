/// The breach prototype (`breach.json`, addendum 04): the server's
/// properties, the access chain, the prizes, the sysop and the programs.
/// Every number the breach rules read is here.
public struct BreachContent: Codable, Sendable, Equatable {
    public var handSize: Int
    public var energy: Int
    public var alarm: BreachAlarm
    /// Alarm per point of a program's LOUD.
    public var loudAlarm: Int
    public var tags: [BreachTag]
    public var osFamilies: [BreachOS]
    public var roles: [BreachRole]
    /// The access a program can give, each at a depth of the chain.
    public var access: [BreachAccess]
    /// What jacking out at each depth is worth.
    public var prizes: [BreachPrize]
    public var sysop: BreachSysop
    public var cards: [BreachCard]
    public var starterDeck: [String]
    /// A run of breaches: the servers in order, and the programs offered
    /// between them.
    public var run: BreachRunPlan
    /// How many programs can run at once.
    public var ram: Int
    /// The password's strength, by policy.
    public var password: BreachPassword
    /// What the alarm at the end says about how you got in.
    public var aftermath: BreachAftermath
    /// The player's rig and relic slots.
    public var rig: BreachRig
    /// How a server's hardware is drawn and revealed.
    public var serverRig: BreachServerRigTables
    /// The region breach's regions and window (addendum 05). Nil: the
    /// chain only.
    public var regions: BreachRegions?

    public func card(_ id: String) -> BreachCard? { cards.first { $0.id == id } }
    public func tag(_ id: String) -> BreachTag? { tags.first { $0.id == id } }
    public func role(_ id: String) -> BreachRole? { roles.first { $0.id == id } }
    public func os(_ id: String) -> BreachOS? { osFamilies.first { $0.id == id } }
    public func accessDefinition(_ id: String) -> BreachAccess? { access.first { $0.id == id } }

    /// A tag as the player reads it: `OLD KERNEL`.
    public func label(tag id: String) -> String { tag(id)?.label ?? id.uppercased() }
    /// An access token as the player reads it: `LOGIN`.
    public func label(access id: String) -> String { accessDefinition(id)?.label ?? id.uppercased() }

    /// The prize for jacking out at `depth`: the deepest one at or above it.
    public func prize(atDepth depth: Int) -> BreachPrize? {
        prizes.filter { $0.depth <= depth }.max { $0.depth < $1.depth }
    }

    /// The deepest depth the chain has: reaching it ends the breach.
    public var maxDepth: Int { access.map(\.depth).max() ?? 0 }
}

/// A run: one breach of each role in `servers`, in order, from the starter
/// deck. After a breach that was not traced, the player picks one of
/// `offered` programs from `pool` to add to the deck for the next. A trace
/// ends the run.
public struct BreachRunPlan: Codable, Sendable, Equatable {
    public var servers: [String]
    public var offered: Int
    public var pool: [String]
}

public struct BreachAlarm: Codable, Sendable, Equatable {
    public var max: Int
}

/// A property a server can have. A hidden one is unknown to the player
/// until a program reveals it or depends on it.
public struct BreachTag: Codable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var hidden: Bool?

    public var isHidden: Bool { hidden ?? false }
}

/// An OS family: the tags every server running it has, and the services
/// it can offer.
public struct BreachOS: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var tags: [String]
    public var services: [String]
}

/// A kind of server: which systems it runs, how exposed it is, how weak
/// its secrets are, how often its sysop acts.
public struct BreachRole: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var osFamilies: [String]
    public var services: BreachRange
    public var weakPolicyPercent: Int
    public var oldKernelPercent: Int
    /// The sysop carries out its plan every this many turns.
    public var sysopEvery: Int
    /// How many servers next to this one the player owns, in this
    /// prototype a number per role. Later: the network map.
    public var ownedNeighbours: BreachRange
}

/// How strong a password is: what the meter starts at.
public struct BreachPassword: Codable, Sendable, Equatable {
    public var weak: Int
    public var strong: Int
}

/// How you got in changes what you leave with: a breach ended at or under
/// `quietAlarm` left a backdoor; one at or over `loudAlarm` put the org on
/// watch.
public struct BreachAftermath: Codable, Sendable, Equatable {
    public var quietAlarm: Int
    public var loudAlarm: Int
}

public struct BreachRange: Codable, Sendable, Equatable {
    public var min: Int
    public var max: Int
}

/// One kind of access: FOOTHOLD, LOGIN, SHELL, ROOT. Its depth is how far
/// down the chain it is.
public struct BreachAccess: Codable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var depth: Int
}

/// What a breach is worth when the player jacks out at `depth`. A banked
/// prize is kept even if the line is traced later.
public struct BreachPrize: Codable, Sendable, Equatable {
    public var depth: Int
    public var name: String
    public var text: String
    public var banked: Bool
}

public struct BreachSysop: Codable, Sendable, Equatable {
    public var intents: [BreachIntent]
}

/// Something the sysop does. It plans one, shows it, and carries it out on
/// its turn. Deeper access wakes harsher plans (`minDepth`).
public struct BreachIntent: Codable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var minDepth: Int
    public var alarm: Int?
    /// Access it takes away.
    public var removes: [String]?
    /// A tag it changes on the server, into `to`.
    public var patches: String?
    public var to: String?
    /// The password is changed: its meter goes back to full strength.
    public var resetsPassword: Bool?

    public init(
        id: String, label: String, minDepth: Int, alarm: Int? = nil, removes: [String]? = nil,
        patches: String? = nil, to: String? = nil
    ) {
        self.id = id
        self.label = label
        self.minDepth = minDepth
        self.alarm = alarm
        self.removes = removes
        self.patches = patches
        self.to = to
    }
}
