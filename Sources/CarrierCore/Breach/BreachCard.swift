/// A program in the breach. Each stage of the break-in is a different kind
/// of lock, and programs are made for one: opening a service, chipping the
/// password, setting up and firing an exploit, taking root. It costs energy
/// and makes noise.
public struct BreachCard: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var cost: Int
    /// Noise: each point adds `loudAlarm` to the alarm.
    public var loud: Int
    /// Access the player must hold.
    public var needs: [String]?
    /// Properties the server must have, all of them.
    public var needsTags: [String]?
    /// Properties the server must have, at least one of them.
    public var anyTags: [String]?
    /// Servers next to this one the player must own.
    public var needsOwned: Int?
    /// It fires only after a setup this turn (`primes`).
    public var needsPrimed: Bool?
    /// Access it gives.
    public var gives: [String]?
    /// It reveals the server's hidden properties.
    public var reveals: Bool?
    /// It takes this much off the password's strength.
    public var chip: Int?
    /// It takes this much off the password for each owned neighbour.
    public var chipPerOwned: Int?
    /// It sets up a combo for the rest of the turn.
    public var primes: Bool?
    /// The rest of this turn's programs make half the noise.
    public var halvesLoud: Bool?
    /// Access gained through people, not machines: worth more afterwards.
    public var social: Bool?
    /// It keeps running in RAM after it is played.
    public var daemon: BreachDaemonSpec?
    /// What it does to the regions' locks in the region breach (addendum
    /// 05). The chain ignores it.
    public var hits: [BreachHit]?
    /// Each hit is this much bigger for every region already held (region
    /// breach).
    public var bonusPerHeld: Int?
    /// How it looks on the wire in a frontend. No rule reads it.
    public var net: BreachNetPattern?

    public var needed: [String] { needs ?? [] }
    public var regionHits: [BreachHit] { hits ?? [] }
    public var neededTags: [String] { needsTags ?? [] }
    public var oneOfTags: [String] { anyTags ?? [] }
    public var neededOwned: Int { needsOwned ?? 0 }
    public var given: [String] { gives ?? [] }
    public var isReveal: Bool { reveals ?? false }
    public var isPrimer: Bool { primes ?? false }
    public var isPivot: Bool { halvesLoud ?? false }
    public var isSocial: Bool { social ?? false }
    /// Whether it works on the password meter.
    public var chips: Bool { (chip ?? 0) > 0 || (chipPerOwned ?? 0) > 0 || (daemon?.chipPerTurn ?? 0) > 0 }
}

/// What a running program does each turn: chip the password, or count down
/// and then give access.
public struct BreachDaemonSpec: Codable, Sendable, Equatable {
    public var chipPerTurn: Int?
    public var afterTurns: Int?
    public var gives: [String]?
    /// Region breach: these hits land at every end of turn while it runs.
    public var hitsPerTurn: [BreachHit]?
    /// Region breach: while it runs, the sysop cannot take a region back.
    public var guardsRegions: Bool?

    public var isGuard: Bool { guardsRegions ?? false }
    public var turnHits: [BreachHit] { hitsPerTurn ?? [] }
}

/// A program running in RAM, and the turns it has left to wait.
public struct BreachDaemon: Codable, Sendable, Equatable {
    public let card: CardInstance
    public internal(set) var turnsLeft: Int?

    public var cardID: String { card.cardID }
}
