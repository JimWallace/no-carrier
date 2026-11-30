/// The region breach (addendum 05): the server's three regions fought over
/// by the player and the sysop, as in a card game with locations. Each side
/// plays cards into regions; the side with more power holds a region; hold
/// `hold` of them when the window closes after `window` turns.
public struct BreachContest: Codable, Sendable, Equatable {
    public var window: Int
    public var hold: Int
    /// The regions, left to right.
    public var regions: [String]
    /// Cards each side can have in one region.
    public var slots: Int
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
    /// What a sysop's rig can hide: traits that bend a rule in its favour
    /// (or, now and then, against it).
    public var sysopTraits: [BreachSysopTrait]
    /// What holding each region tells you about the sysop's rig.
    public var intel: [BreachIntel]

    public func rule(_ id: String) -> BreachRegionRule? { rules.first { $0.id == id } }
    public func sysopCard(_ id: String) -> BreachSysopCard? { sysopCards.first { $0.id == id } }
    public func sysopRig(_ role: String) -> BreachSysopRig? { sysopRigs.first { $0.role == role } }
    public func trait(_ id: String) -> BreachSysopTrait? { sysopTraits.first { $0.id == id } }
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
        case .bonus: return "YOUR CARDS HERE +\(value)"
        case .cap: return "ONLY \(value) OF YOUR CARDS FIT HERE"
        case .double: return "ON PLAY HAPPENS TWICE HERE"
        case .loud: return "LOUD X\(value / 100) HERE"
        case .quiet: return "ONLY QUIET CARDS HERE"
        case .iceBonus: return "SYSOP CARDS HERE +\(value)"
        }
    }
}

/// A program's one ability in the region breach.
public struct BreachAbility: Codable, Sendable, Equatable {
    public enum Operation: String, Codable, Sendable {
        /// ON PLAY: delete the sysop's weakest ICE here.
        case kill
        /// ON PLAY: take a sysop cards here with `amount` power or less.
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
        /// ON PLAY: one of the sysop's hidden traits is revealed.
        case fingerprint
        /// ON PLAY: the sysop's rig numbers are revealed.
        case sniff
        /// ON PLAY: draw `amount` cards.
        case draw
        /// ON PLAY: +`amount` energy next turn.
        case energy
        /// ONGOING: +`amount` power while in `region`.
        case home
        /// ON PLAY: the alarm goes down by `amount`.
        case scrub
        /// Power for `target`, `amount` times `scale`, when `trigger` says.
        case power
    }

    /// When a `power` ability acts.
    public enum Trigger: String, Codable, Sendable {
        case onPlay, ongoing, eachTurn
        /// Each time you play another card into its region.
        case onYourPlay
        /// Each time a sysop card lands in its region.
        case onSysopPlay

        /// Whether it acts once and leaves its power behind, rather than
        /// counting while it stands.
        public var isOneShot: Bool { self != .ongoing }
    }

    /// Whose power a `power` ability changes, in its region.
    public enum Target: String, Codable, Sendable {
        case itself = "self"
        case others
        case yours
        case sysop
    }

    /// What a `power` ability counts, in its region: its `amount` once per
    /// thing counted.
    public enum Scale: String, Codable, Sendable {
        /// Your other cards.
        case yourCard
        case sysopCard
        /// Every other card, either side.
        case anyCard
        /// Regions you hold. Only for an ability that acts once.
        case regionHeld
    }

    public var op: Operation
    public var amount: Int?
    /// The region a `home` card belongs to.
    public var region: String?
    public var trigger: Trigger?
    public var target: Target?
    public var scale: Scale?

    /// The keyword the card shows.
    public var keyword: String {
        switch op {
        case .kill, .steal: "ON PLAY"
        case .boost, .protect, .perCard, .home: "ONGOING"
        case .grow: "EACH TURN"
        case .hidden: "HIDDEN"
        case .fingerprint, .sniff, .draw, .energy, .scrub: "ON PLAY"
        case .power:
            switch trigger ?? .onPlay {
            case .onPlay: "ON PLAY"
            case .ongoing: "ONGOING"
            case .eachTurn: "EACH TURN"
            case .onYourPlay: "WHEN YOU PLAY HERE"
            case .onSysopPlay: "WHEN THE SYSOP PLAYS HERE"
            }
        }
    }

    /// What it does, after the keyword.
    public var text: String {
        let value = amount ?? 0
        switch op {
        case .kill: return "DELETE THE SYSOP'S WEAKEST CARD HERE."
        case .steal: return "STEAL ONE SYSOP CARD UP TO \(value) POWER."
        case .boost: return "YOUR OTHER CARDS HERE +\(value)."
        case .protect: return "YOUR CARDS HERE CANNOT BE DELETED."
        case .grow: return "+\(value) POWER."
        case .hidden: return "THE SYSOP CANNOT SEE IT."
        case .perCard: return "+\(value) POWER PER OTHER CARD HERE."
        case .fingerprint: return "REVEAL ONE SYSOP TRAIT. NONE LEFT: DRAW 1."
        case .sniff: return "REVEAL THE SYSOP'S RIG."
        case .draw: return value == 1 ? "DRAW 1 CARD." : "DRAW \(value) CARDS."
        case .energy: return "+\(value) ENERGY NEXT TURN."
        case .home: return "+\(value) POWER IN \(region ?? "ITS REGION")."
        case .scrub: return "ALARM -\(value)."
        case .power: return powerText
        }
    }
}

extension BreachAbility {
    /// A `power` ability's text: `YOUR OTHER CARDS HERE +1 PER SYSOP CARD HERE.`
    var powerText: String {
        let value = amount ?? 0
        let signed = value < 0 ? "\(value)" : "+\(value)"
        let whom: String
        switch target ?? .itself {
        case .itself: whom = "\(signed) POWER"
        case .others: whom = "YOUR OTHER CARDS HERE \(signed)"
        case .yours: whom = "YOUR CARDS HERE \(signed)"
        case .sysop: whom = "SYSOP CARDS HERE \(signed)"
        }
        let per: String
        switch scale {
        case nil: per = ""
        case .yourCard: per = " PER YOUR OTHER CARD HERE"
        case .sysopCard: per = " PER SYSOP CARD HERE"
        case .anyCard: per = " PER OTHER CARD HERE"
        case .regionHeld: per = " PER REGION YOU HOLD"
        }
        return whom + per + "."
    }
}

/// One of the sysop's cards.
public struct BreachSysopCard: Codable, Sendable, Equatable {
    public enum Operation: String, Codable, Sendable {
        /// A sysop card with `amount` power joins the region.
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
        case .ice: return "\(value)"
        case .kill: return "DELETES YOUR STRONGEST"
        case .weaken: return "YOUR CARDS -\(value)"
        case .trap: return "YOUR NEXT CARD IS DELETED"
        case .alarm: return "ALARM +\(value)"
        }
    }

    /// The card as its next-move plate reads: `FIREWALL 3`, or
    /// `KILL SESSION: DELETES YOUR STRONGEST`.
    public var telegraph: String {
        op == .ice ? "\(name) \(amount ?? 0)" : "\(name): \(text)"
    }
}

/// The sysop's rig on one server role: what makes it stronger or weaker.
public struct BreachSysopRig: Codable, Sendable, Equatable {
    public var role: String
    /// Its machine, part by part, as its panel shows it: each part names
    /// the number it stands for, like the player's rig.
    public var parts: [BreachRigPart]
    public var startEnergy: Int
    public var maxEnergy: Int
    public var openingHand: Int
    public var drawPerTurn: Int
    public var deck: [String]
    /// Whether noise counts on this server: the alarm, LOUD, TRACE and the
    /// rules and traits about noise. Off on the first, easiest servers.
    public var alarm: Bool
    /// How many traits it hides, drawn from `traitPool`.
    public var traits: Int
    public var traitPool: [String]
}

/// A hidden quirk of the sysop's rig. It shows when it first fires, when
/// intel finds it, or when FINGERPRINT does.
public struct BreachSysopTrait: Codable, Sendable, Equatable {
    public enum Operation: String, Codable, Sendable {
        /// Each LOUD card you play adds ICE with `amount` power in its region.
        case ids
        /// Once: the first region you hold at the end of a turn gets ICE
        /// with `amount` power, before the sysop plays.
        case backupTapes
        /// Every `amount`th turn: your weakest program in `region` is deleted.
        case autoPatch
        /// On turn `turn` the sysop has `amount` more energy.
        case secondAdmin
        /// The sysop plays nothing on turn 1. A weakness.
        case lazyAdmin
    }

    public var id: String
    public var name: String
    public var op: Operation
    public var amount: Int?
    public var turn: Int?
    public var region: String?

    /// What it does, as its panel reads once found.
    public var text: String {
        let value = amount ?? 0
        switch op {
        case .ids: return "YOUR LOUD CARDS GIVE THE SYSOP +\(value) WHERE THEY LAND"
        case .backupTapes: return "A SYSOP CARD (\(value)) LANDS IN THE FIRST REGION YOU HOLD"
        case .autoPatch: return "EVERY \(value) TURNS, YOUR WEAKEST CARD IN \(region ?? "?") IS DELETED"
        case .secondAdmin: return "TURN \(turn ?? 0): IT HAS +\(value) ENERGY"
        case .lazyAdmin: return "IT SLEEPS THROUGH TURN 1"
        }
    }
}

/// What holding a region tells you about the sysop's rig.
public struct BreachIntel: Codable, Sendable, Equatable {
    public enum Spec: String, Codable, Sendable, CaseIterable {
        case energy
        case hand
        case deck
    }

    public var region: String
    public var reveals: [Spec]
    /// Hidden traits it reveals, in the order they were drawn.
    public var traits: Int
}
