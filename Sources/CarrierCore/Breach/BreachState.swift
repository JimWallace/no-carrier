/// One breach in progress. A value: the engine returns a new one per action.
public struct BreachState: Codable, Sendable, Equatable {
    public let seed: UInt64
    public internal(set) var server: BreachServer
    /// The server's properties the player knows: the visible ones, and
    /// hidden ones once revealed.
    public internal(set) var known: [String]
    /// Access held, in the order it was gained.
    public internal(set) var access: [String] = []
    public internal(set) var hand: [CardInstance] = []
    public internal(set) var drawPile: [CardInstance]
    public internal(set) var discardPile: [CardInstance] = []
    public internal(set) var energy = 0
    public internal(set) var alarm = 0
    public internal(set) var turn = 0
    /// The prize depths already banked: kept even if the line is traced.
    public internal(set) var banked: [Int] = []
    /// What the sysop plans to do, and how many ends of turn until it does
    /// (0: at the end of this turn).
    public internal(set) var sysopPlan: BreachIntent?
    public internal(set) var sysopIn = 0
    public internal(set) var outcome: BreachOutcome?
    /// The password meter: what is left of its strength, and what it
    /// started at.
    public internal(set) var password: Int
    public let passwordMax: Int
    /// A combo set up this turn.
    public internal(set) var primed = false
    /// PIVOT: the rest of this turn's programs make half the noise.
    public internal(set) var halfLoud = false
    /// Programs running in RAM.
    public internal(set) var daemons: [BreachDaemon] = []
    /// LOGIN came through people (PHISH, PASSWORD REUSE).
    public internal(set) var socialLogin = false
    /// The deepest depth reached: what the player has learned of the
    /// server stays learned when access is lost.
    public internal(set) var deepest = 0
    /// The region breach (addendum 05): what is left of each region's lock,
    /// in `BreachRegions.list` order, and what it started at. Nil in the
    /// chain. ACCOUNTS mirrors the password meter.
    public internal(set) var regionLeft: [Int]?
    public internal(set) var regionMax: [Int]?
    var rng: Xoshiro256StarStar

    public var isOver: Bool { outcome != nil }

    init(
        seed: UInt64, server: BreachServer, known: [String], drawPile: [CardInstance], password: Int,
        rng: Xoshiro256StarStar
    ) {
        self.password = password
        self.passwordMax = password
        self.seed = seed
        self.server = server
        self.known = known
        self.drawPile = drawPile
        self.rng = rng
    }
}
