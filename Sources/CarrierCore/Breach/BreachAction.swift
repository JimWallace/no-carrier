/// What the player can do in a breach. Hand indices count from 0.
public enum BreachAction: Codable, Sendable, Equatable {
    /// Runs a program from the hand.
    case play(handIndex: Int)
    /// Region breach: runs a program from the hand in a region.
    case playInto(handIndex: Int, region: Int)
    /// Ends the turn: the hand goes to the discard pile, the sysop's clock
    /// moves, and a new hand is drawn.
    case endTurn
    /// Leaves now with the prize for the depth held.
    case jackOut
}

/// How a breach ended.
public enum BreachOutcome: Codable, Sendable, Equatable {
    /// Left with the prize for this depth.
    case jackedOut(depth: Int)
    /// Reached the bottom of the chain.
    case rooted
    /// The alarm filled. Only a banked prize is kept.
    case traced
    /// Region breach: the last turn ended with too few regions held. Only a
    /// banked prize is kept.
    case timeUp(held: Int)
}

/// Why the engine refused an action. The action changes nothing.
public enum BreachRejectReason: String, Codable, Sendable, Equatable {
    case over
    case noSuchCard
    case noEnergy
    case missingAccess
    case wrongSystem
    case nothingToGain
    case needsOwned
    case needsSetup
    case ramFull
    case needsRegion
    case regionFull
    case tooLoud

    public var label: String {
        switch self {
        case .over: "SESSION OVER"
        case .noSuchCard: "NO SUCH CARD"
        case .noEnergy: "NOT ENOUGH ENERGY"
        case .missingAccess: "MISSING ACCESS"
        case .wrongSystem: "WRONG SYSTEM"
        case .nothingToGain: "NOTHING TO GAIN"
        case .needsOwned: "NEEDS AN OWNED NEIGHBOUR"
        case .needsSetup: "NEEDS A SETUP THIS TURN"
        case .ramFull: "RAM FULL"
        case .needsRegion: "CLICK A REGION"
        case .regionFull: "REGION FULL"
        case .tooLoud: "ONLY QUIET CARDS HERE"
        }
    }
}
