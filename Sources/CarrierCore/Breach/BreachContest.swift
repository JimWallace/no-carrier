/// The region breach (addendum 05): the server's three regions fought over
/// by the player and the sysop, as in a card game with locations. Each side
/// plays cards into regions; the side with more power holds a region; hold
/// `hold` of them when the window closes after `window` turns.
public struct BreachContest: Codable, Sendable, Equatable {
    public var window: Int
    public var hold: Int
    /// The regions, left to right.
    public var regions: [String]
    /// The player's draw: an opening hand, one card a turn, the hand kept,
    /// no reshuffle. Energy ramps from `startEnergy` to `maxEnergy`.
    public var openingHand: Int
    public var drawPerTurn: Int
    public var maxHand: Int
    public var startEnergy: Int
    public var maxEnergy: Int
    /// The player's programs for this mode (ids in `BreachContent.cards`).
    public var starterDeck: [String]
    /// The programs offered after a region breach.
    public var pool: [String]
    /// The rules a region can have; three are dealt per server.
    public var rules: [BreachRegionRule]
    public var sysopCards: [BreachSysopCard]
    /// The sysop's rig for each server role: its energy, draw and deck.
    public var sysopRigs: [BreachSysopRig]

    public func rule(_ id: String) -> BreachRegionRule? { rules.first { $0.id == id } }
    public func sysopCard(_ id: String) -> BreachSysopCard? { sysopCards.first { $0.id == id } }
    public func sysopRig(_ role: String) -> BreachSysopRig? { sysopRigs.first { $0.role == role } }
}

/// A region's rule. It applies once the region is revealed.
public struct BreachRegionRule: Codable, Sendable, Equatable {
    public enum Operation: String, Codable, Sendable {
        /// Your programs here have +`amount` power.
        case bonus
        /// At most `amount` of your programs here.
        case cap
        /// ON PLAY abilities here happen twice.
        case double
        /// Cards played here make `amount` percent of their noise.
        case loud
        /// Only cards with no noise can be played here.
        case quiet
        /// The sysop's ICE here has +`amount` power.
        case iceBonus
    }

    public var id: String
    /// Up to 12 characters.
    public var name: String
    public var op: Operation
    public var amount: Int?

    /// What the rule does, in the terminal voice.
    public var text: String {
        let value = amount ?? 0
        switch op {
        case .bonus: return "YOUR PROGRAMS HERE +\(value)"
        case .cap: return "ONLY \(value) PROGRAMS FIT HERE"
        case .double: return "ON PLAY HAPPENS TWICE HERE"
        case .loud: return "CARDS HERE MAKE \(value)% NOISE"
        case .quiet: return "ONLY QUIET CARDS HERE"
        case .iceBonus: return "SYSOP ICE HERE +\(value)"
        }
    }
}

/// A program's one ability in the region breach.
public struct BreachAbility: Codable, Sendable, Equatable {
    public enum Operation: String, Codable, Sendable {
        /// ON PLAY: delete the sysop's weakest ICE here.
        case kill
        /// ON PLAY: take a sysop ICE here with `amount` power or less.
        case steal
        /// ONGOING: your other programs here +`amount`.
        case boost
        /// ONGOING: your programs here cannot be deleted.
        case protect
        /// EACH TURN: +`amount` power.
        case grow
        /// HIDDEN: the sysop cannot see or target it.
        case hidden
        /// FINISHER: +`amount` power for every other card here, either side.
        case perCard
    }

    public var op: Operation
    public var amount: Int?

    /// The keyword the card shows.
    public var keyword: String {
        switch op {
        case .kill, .steal: "ON PLAY"
        case .boost, .protect: "ONGOING"
        case .grow: "EACH TURN"
        case .hidden: "HIDDEN"
        case .perCard: "FINISHER"
        }
    }

    /// What it does, after the keyword.
    public var text: String {
        let value = amount ?? 0
        switch op {
        case .kill: return "DELETE THE WEAKEST ICE HERE."
        case .steal: return "STEAL AN ICE HERE UP TO \(value) PWR."
        case .boost: return "YOUR OTHER PROGRAMS HERE +\(value)."
        case .protect: return "YOUR PROGRAMS HERE CANNOT BE DELETED."
        case .grow: return "+\(value) PWR."
        case .hidden: return "THE SYSOP CANNOT SEE IT."
        case .perCard: return "+\(value) PWR PER OTHER CARD HERE."
        }
    }
}

/// One of the sysop's cards.
public struct BreachSysopCard: Codable, Sendable, Equatable {
    public enum Operation: String, Codable, Sendable {
        /// ICE with `amount` power joins the region.
        case ice
        /// Deletes your strongest program the sysop can see here.
        case kill
        /// Your programs here lose `amount` power.
        case weaken
        /// The next program you play here is deleted.
        case trap
        /// The alarm rises by `amount`. Played into no region.
        case alarm
    }

    public var id: String
    public var name: String
    public var cost: Int
    public var op: Operation
    public var amount: Int?

    public var needsRegion: Bool { op != .alarm }

    /// What it does, as its telegraph reads.
    public var text: String {
        let value = amount ?? 0
        switch op {
        case .ice: return "ICE +\(value)"
        case .kill: return "DELETES YOUR STRONGEST"
        case .weaken: return "YOUR PROGRAMS -\(value)"
        case .trap: return "NEXT PROGRAM DELETED"
        case .alarm: return "ALARM +\(value)"
        }
    }
}

/// The sysop's rig on one server role: what makes it stronger or weaker.
public struct BreachSysopRig: Codable, Sendable, Equatable {
    public var role: String
    /// Its machine, as its panel shows it.
    public var cpu: String
    public var startEnergy: Int
    public var maxEnergy: Int
    public var openingHand: Int
    public var drawPerTurn: Int
    public var deck: [String]
}
