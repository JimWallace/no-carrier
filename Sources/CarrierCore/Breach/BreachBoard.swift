/// The region breach's board: each region with its rule and what each side
/// has played there, the sysop's deck and hand, and its next moves.
public struct BreachBoard: Codable, Sendable, Equatable {
    public internal(set) var regions: [BreachRegionState]
    public internal(set) var sysopDeck: [CardInstance]
    public internal(set) var sysopHand: [CardInstance]
    public internal(set) var sysopEnergy: Int
    /// What the sysop will play at the end of this turn, in order. Shown to
    /// the player.
    public internal(set) var sysopNext: [BreachSysopPlay]
    /// The sysop's traits, in the order drawn, and those the player knows.
    public internal(set) var traits: [String] = []
    public internal(set) var knownTraits: [String] = []
    /// The sysop's rig numbers the player knows.
    public internal(set) var knownSpecs: [BreachIntel.Spec] = []
    /// Regions whose intel has been read.
    public internal(set) var scouted: [Bool] = []
    /// BACKUP TAPES has been used.
    public internal(set) var backupUsed = false
    /// Uids for cards a trait makes, apart from both decks.
    public internal(set) var nextUID = 2000
    /// The regions the player held when this turn began: what JACK OUT
    /// keeps, so a card played and then abandoned counts for nothing.
    public internal(set) var heldAtStart = 0
    /// The order in which the sysop weighs regions this turn, drawn from the
    /// state's PRNG: the first of equally good regions wins.
    public internal(set) var regionOrder: [Int] = []
    /// Energy the player gets on top of the next turn's.
    public internal(set) var energyNext = 0
}

public struct BreachRegionState: Codable, Sendable, Equatable {
    public let name: String
    public let ruleID: String?
    public internal(set) var revealed: Bool
    public internal(set) var programs: [BreachUnit]
    public internal(set) var ice: [BreachUnit]
    /// A sysop HONEYPOT waits for the next program played here.
    public internal(set) var trapped: Bool
}

/// A card on the board, on either side.
public struct BreachUnit: Codable, Sendable, Equatable {
    public let uid: Int
    public let cardID: String
    /// Its own power, before the region's rule and other cards.
    public internal(set) var power: Int
    /// A player program whose card is HIDDEN.
    public let hidden: Bool
    /// An ICE the player took: it plays for the player.
    public let stolen: Bool
}

/// One planned sysop move: a card from its hand, and the region it goes to.
public struct BreachSysopPlay: Codable, Sendable, Equatable {
    public let card: CardInstance
    public let region: Int?
}
