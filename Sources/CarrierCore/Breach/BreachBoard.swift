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
