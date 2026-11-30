/// One track: what a frontend's synth plays, in integers. A seed composes
/// one (`MusicComposer` in CarrierMusic), or `music.json` holds it as an
/// authored track, so a fixed set of tracks can replace composing without a
/// change to the synth.
public struct MusicScore: Codable, Sendable, Equatable {
    public var name: String
    /// The MIDI note of the root, in the bass register.
    public var root: Int
    public var mode: String
    /// The chord loop: each chord is four notes, in semitones above the root.
    public var chords: [[Int]]
    /// The loop at high stress, played instead of `chords`.
    public var tenseChords: [[Int]]
    /// The calm tempo.
    public var bpm: Int
    /// The arpeggio's cycle: each entry is a chord tone (0 to 3) plus 4 per
    /// octave up.
    public var arp: [Int]
    /// The 16ths of the bar (0 to 15) on which the arpeggio rests while
    /// the arrangement is thin.
    public var arpRests: [Int]
    /// The 16ths on which the arpeggio doubles up at high stress.
    public var arpRatchets: [Int]
    public var bass: MusicBassStyle
    /// The 16ths on which the bass is accented.
    public var bassAccents: [Int]
    /// One weight per 16th, 0 to 99: a hat plays when the density passes it.
    public var hats: [Int]
    /// The 16ths of the metallic hits at high stress.
    public var metal: [Int]
    /// The 16ths the riff chugs on, when the style has a riff.
    public var riff: [Int]?
    /// The riff's 16ths that ring open instead of muted.
    public var riffOpen: [Int]?
    /// The riff's written bars, played in turn: each step a rest or
    /// semitones above the chord's root.
    public var riffNotes: [[Int?]]?
    /// The bass's written bars, as `riffNotes`.
    public var bassNotes: [[Int?]]?
    /// The lead theme's bars: each step a rest or a chord tone (0 to 3,
    /// plus 4 per octave).
    public var leadNotes: [[Int?]]?

    public init(
        name: String, root: Int, mode: String, chords: [[Int]], tenseChords: [[Int]], bpm: Int, arp: [Int],
        arpRests: [Int], arpRatchets: [Int], bass: MusicBassStyle, bassAccents: [Int], hats: [Int], metal: [Int],
        riff: [Int]? = nil, riffOpen: [Int]? = nil, riffNotes: [[Int?]]? = nil, bassNotes: [[Int?]]? = nil,
        leadNotes: [[Int?]]? = nil
    ) {
        self.name = name
        self.root = root
        self.mode = mode
        self.chords = chords
        self.tenseChords = tenseChords
        self.bpm = bpm
        self.arp = arp
        self.arpRests = arpRests
        self.arpRatchets = arpRatchets
        self.bass = bass
        self.bassAccents = bassAccents
        self.hats = hats
        self.metal = metal
        self.riff = riff
        self.riffOpen = riffOpen
        self.riffNotes = riffNotes
        self.bassNotes = bassNotes
        self.leadNotes = leadNotes
    }

    /// The steps in a bar.
    public static let steps = 16
}
