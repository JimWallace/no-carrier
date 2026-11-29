/// The region breach (addendum 05): the server split into three regions,
/// each with a lock to break, held or lost turn by turn. Hold `hold` of them
/// when the connection window closes after `window` turns and the machine
/// is yours.
///
/// The deck is drawn as in a card game with locations: a small opening
/// hand, one card a turn, the hand kept between turns and no reshuffle, so
/// a breach sees most of the deck once. Energy ramps with the turn.
public struct BreachRegions: Codable, Sendable, Equatable {
    public var window: Int
    public var hold: Int
    public var list: [BreachRegionDefinition]
    /// Cards drawn before turn 1.
    public var openingHand: Int
    /// Cards drawn at the start of every turn, turn 1 included.
    public var drawPerTurn: Int
    /// The most cards a hand holds; a draw past it stays in the deck.
    public var maxHand: Int
    /// Energy on turn 1; it rises by 1 a turn up to `maxEnergy`.
    public var startEnergy: Int
    public var maxEnergy: Int
    /// The programs offered after a region breach, instead of `run.pool`.
    public var pool: [String]
}

/// One region: the access holding it stands for, and its lock's strength.
/// ACCOUNTS uses the password meter (`usesPassword`), so its strength
/// comes from the password policy.
public struct BreachRegionDefinition: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    /// The access the player holds while the region is theirs.
    public var access: String
    public var strength: Int
    /// A harder lock on a server with this property.
    public var harderTag: String?
    public var harderStrength: Int?
    public var usesPassword: Bool?
    /// The kind of server property the region's panel shows (`svc`,
    /// `policy`, `kernel`). No rule reads it.
    public var shows: String?
    /// That kind as the player reads it (`PORTS`).
    public var showsName: String?

    public var isPassword: Bool { usesPassword ?? false }
}

/// What a program does to a region's lock in the region breach.
public struct BreachHit: Codable, Sendable, Equatable {
    public var region: String
    public var amount: Int
}
