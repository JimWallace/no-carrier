/// A lead theme: written melody bars, the hook of a style. A seed picks two
/// bars, and the lead plays them over two bars, then leaves two bars of
/// space, so the hook comes and goes. Each step is a rest or a chord tone,
/// as the arpeggio counts them: 0 to 3 are the chord's root, third, fifth
/// and seventh, and each 4 more is an octave up (0 to 11). A note lasts
/// until the next.
public struct MusicLead: Codable, Sendable, Equatable {
    /// The depth (0 to 3) from which the lead plays.
    public var depth: Int
    /// The stress (0 to 100) from which it plays; 101 is never.
    public var from: Int
    /// The written bars.
    public var cells: [[Int?]]
    /// How it sounds, in percent of the synth's defaults.
    public var voice: MusicVoicePatch

    public init(depth: Int, from: Int, cells: [[Int?]], voice: MusicVoicePatch) {
        self.depth = depth
        self.from = from
        self.cells = cells
        self.voice = voice
    }
}
