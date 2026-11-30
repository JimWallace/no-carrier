/// The soundtrack's data (`music.json`): the roots every style shares, the
/// styles a track can be composed in, which styles each place in the game
/// plays, and when a mode's state reads as a blow to come. Only the
/// frontends read it; no rule does.
public struct MusicContent: Codable, Sendable, Equatable {
    /// MIDI notes a track's root can be (the bass register). Every style
    /// shares them, so one run keeps one key from the map to the fight.
    public var roots: [Int]
    public var styles: [MusicStyle]
    /// The styles each place in the game draws from, one entry per place.
    public var contexts: [MusicContextStyles]
    /// When the game's state reads as a blow to come.
    public var moods: MusicMoodThresholds

    public init(
        roots: [Int], styles: [MusicStyle], contexts: [MusicContextStyles], moods: MusicMoodThresholds
    ) {
        self.roots = roots
        self.styles = styles
        self.contexts = contexts
        self.moods = moods
    }

    /// The style named `id`.
    public func style(_ id: String) -> MusicStyle? {
        styles.first { $0.id == id }
    }

    /// The ids of the styles `context` draws from; empty when none is listed.
    public func styleIDs(for context: MusicContext) -> [String] {
        contexts.first { $0.context == context }?.styles ?? []
    }
}

/// A scale: semitones above the root, seven of them, the first 0.
public struct MusicMode: Codable, Sendable, Equatable {
    public var name: String
    public var steps: [Int]
}

public struct MusicTempo: Codable, Sendable, Equatable {
    /// The calm tempo a seed picks, both ends included.
    public var minBpm: Int
    public var maxBpm: Int
    /// How much faster full stress plays, in percent of the calm tempo.
    public var stressBoostPercent: Int
}

/// How the bass moves once it drives.
public enum MusicBassStyle: String, Codable, Sendable, Equatable, CaseIterable {
    /// Every 16th.
    case rolling
    /// Three 16ths of every four.
    case gallop
    /// The off-beat 8ths and the downbeats.
    case offbeat
}

/// The stress (0 to 100) and depth (0 to 3) at which each part comes in.
public struct MusicArrangement: Codable, Sendable, Equatable {
    /// The arpeggio and the soft ticks.
    public var arpDepth: Int
    /// The bass pulse and the hats.
    public var bassDepth: Int
    /// The soft heartbeat kick.
    public var beatDepth: Int
    /// Chords change every bar from here, every two bars below.
    public var chordEveryBarFrom: Int
    /// The bass rolls in 16ths from here, pulses in 8ths below.
    public var drivingFrom: Int
    /// The snare on beat 3 from here (with `beatDepth`).
    public var backbeatFrom: Int
    /// Four on the floor from here (with `beatDepth`): the drive of a
    /// line about to drop.
    public var floorFrom: Int
    /// The tonic and flat-two loop from here.
    public var tenseFrom: Int
    /// The alarm's two-tone pulse from here.
    public var pulseFrom: Int
    /// Glitches start above this.
    public var glitchFrom: Int
    /// The chance of a glitch on a 16th at full stress, in percent.
    public var glitchPercentAtMax: Int
    /// The hats' density at no stress and at full stress, in percent.
    public var hatDensity: MusicRange
    /// The filters' cutoff at no stress and at full stress, in Hz.
    public var cutoffHz: MusicRange
}

/// The shape of a phrase once the beat plays: it grooves, then the last
/// `breakdownBars` drop the drums (the last `buildBars` of them build back
/// up), and the next phrase opens on a drop. Above `breakdownsBelow` the
/// line is too hot for a rest, and the groove never stops.
public struct MusicPhrasing: Codable, Sendable, Equatable {
    /// The bars in one phrase.
    public var bars: Int
    /// The bars at the end of a phrase with no drums.
    public var breakdownBars: Int
    /// The last bars of the breakdown, which build to the drop.
    public var buildBars: Int
    /// The stress from which a phrase never breaks down.
    public var breakdownsBelow: Int

    public init(bars: Int, breakdownBars: Int, buildBars: Int, breakdownsBelow: Int) {
        self.bars = bars
        self.breakdownBars = breakdownBars
        self.buildBars = buildBars
        self.breakdownsBelow = breakdownsBelow
    }
}

/// Two ends of a range, both included.
public struct MusicRange: Codable, Sendable, Equatable {
    public var low: Int
    public var high: Int

    public init(low: Int, high: Int) {
        self.low = low
        self.high = high
    }

    /// The value at `percent` of the way from `low` to `high` (integers,
    /// rounding down).
    public func at(percent: Int) -> Int {
        low + (high - low) * min(max(percent, 0), 100) / 100
    }
}

/// How often a composed track's patterns rest, ratchet, accent or ring, in
/// percent of the bar's steps, and the tense chord loop (semitones above
/// the root).
public struct MusicComposerTables: Codable, Sendable, Equatable {
    public var arpRestPercent: Int
    public var arpRatchetPercent: Int
    public var bassAccentPercent: Int
    public var metalPercent: Int
    public var tenseChords: [[Int]]
}

/// Where a mode's state turns into a blow to come.
public struct MusicMoodThresholds: Codable, Sendable, Equatable {
    /// A sysop move that would push the breach's alarm to this percent.
    public var blowFromPercent: Int
    /// The contract's stress at which a blow is near.
    public var imminentFrom: Int
    /// The breach server roles whose region breach plays as a fight; every
    /// other role is the sysop's own fight, the boss.
    public var regionFightRoles: [String]
}
