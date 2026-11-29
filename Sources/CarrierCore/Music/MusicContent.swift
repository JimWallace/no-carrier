/// The soundtrack's data (`music.json`): every choice a seed can make when it
/// composes a track, the authored tracks that would replace composing, and
/// how the game's stress and depth drive the arrangement. Only the
/// frontends read it; no rule does.
public struct MusicContent: Codable, Sendable, Equatable {
    /// MIDI notes a track's root can be (the bass register).
    public var roots: [Int]
    public var modes: [MusicMode]
    /// Chord loops as scale degrees from 0; each degree is a seventh chord.
    public var progressions: [[Int]]
    public var tempo: MusicTempo
    /// How many steps the arpeggio cycles over, against the 16-step bar.
    public var arpCycles: [Int]
    public var bassStyles: [MusicBassStyle]
    /// Where each part of the arrangement comes in.
    public var arrangement: MusicArrangement
    /// Authored tracks. When there are any, the seed picks one of them
    /// instead of composing a track.
    public var tracks: [MusicScore]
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
