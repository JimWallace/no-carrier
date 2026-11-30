/// One style of track: every choice a seed can make when it composes in
/// it, where each part of the arrangement comes in, how the beat comes and
/// goes, and the patch its voices play with. A style is a genre for the
/// composer to work inside; the seed picks the track.
public struct MusicStyle: Codable, Sendable, Equatable {
    public var id: String
    public var modes: [MusicMode]
    /// Chord loops as scale degrees from 0; each degree is a seventh chord.
    public var progressions: [[Int]]
    public var tempo: MusicTempo
    /// How many steps the arpeggio cycles over, against the 16-step bar.
    public var arpCycles: [Int]
    public var bassStyles: [MusicBassStyle]
    /// Where each part of the arrangement comes in.
    public var arrangement: MusicArrangement
    /// How the beat comes and goes once it plays: grooves, breakdowns,
    /// builds and drops.
    public var phrasing: MusicPhrasing
    /// The odds and chords a composed track draws its patterns with.
    public var composer: MusicComposerTables
    /// How the voices sound, against the synth's own defaults.
    public var patch: MusicPatch
    /// How composed chords are voiced; nil is sevenths.
    public var voicing: MusicVoicing?
    /// The drum pattern; nil is the standard beat.
    public var beat: MusicBeat?
    /// A distorted riff on power chords; nil for none.
    public var riff: MusicRiff?
    /// Written bass bars, as a riff's `cells`: a seed picks two, and the
    /// bass plays them, distorted, instead of its style's pulse. Nil for
    /// the pulse.
    public var bassCells: [[Int?]]?
    /// A written lead theme, the style's hook; nil for none.
    public var lead: MusicLead?
    /// Authored tracks. When there are any, the seed picks one of them
    /// instead of composing a track.
    public var tracks: [MusicScore]
}
