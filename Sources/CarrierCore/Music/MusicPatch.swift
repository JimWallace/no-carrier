/// How a style's voices sound. Every number is a percent of the synth's
/// own default for that voice, so 100 everywhere is the original sound;
/// the envelopes and filter shapes themselves stay in the synth.
public struct MusicPatch: Codable, Sendable, Equatable {
    public var pad: MusicVoicePatch
    public var arp: MusicVoicePatch
    public var bass: MusicVoicePatch
    public var kit: MusicKitPatch

    public init(pad: MusicVoicePatch, arp: MusicVoicePatch, bass: MusicVoicePatch, kit: MusicKitPatch) {
        self.pad = pad
        self.arp = arp
        self.bass = bass
        self.kit = kit
    }
}

/// One pitched voice: its wave, and its level, attack, decay, brightness
/// (the filter's cutoff), drive and share of the reverb in percent of the
/// default, and how many octaves it sits above where it would.
public struct MusicVoicePatch: Codable, Sendable, Equatable {
    public var wave: MusicWave
    public var level: Int
    public var attack: Int
    public var decay: Int
    public var bright: Int
    public var drive: Int
    public var space: Int
    /// Octaves up (or down, negative) from the voice's register.
    public var octave: Int

    public init(
        wave: MusicWave, level: Int = 100, attack: Int = 100, decay: Int = 100, bright: Int = 100,
        drive: Int = 100, space: Int = 100, octave: Int = 0
    ) {
        self.wave = wave
        self.level = level
        self.attack = attack
        self.decay = decay
        self.bright = bright
        self.drive = drive
        self.space = space
        self.octave = octave
    }

    /// The fields that are percents.
    public var percents: [Int] { [level, attack, decay, bright, drive, space] }
}

/// The drums and the beds, each a level in percent of the default, and
/// `pump`, how hard the held voices duck under the kick.
public struct MusicKitPatch: Codable, Sendable, Equatable {
    public var drone: Int
    public var kick: Int
    public var snare: Int
    public var hats: Int
    public var metal: Int
    public var swell: Int
    public var pump: Int

    public init(drone: Int, kick: Int, snare: Int, hats: Int, metal: Int, swell: Int, pump: Int) {
        self.drone = drone
        self.kick = kick
        self.snare = snare
        self.hats = hats
        self.metal = metal
        self.swell = swell
        self.pump = pump
    }

    public var percents: [Int] { [drone, kick, snare, hats, metal, swell, pump] }
}

/// An oscillator's shape.
public enum MusicWave: String, Codable, Sendable, Equatable, CaseIterable {
    case saw
    case square
    /// Soft and hollow: the desk's voice.
    case triangle
    case sine
}
