/// A riff: distorted power chords, palm-muted chugs with some hits left to
/// ring, doubled left and right. The metal guitar of a heavy style.
public struct MusicRiff: Codable, Sendable, Equatable {
    /// The depth (0 to 3) from which the riff plays.
    public var depth: Int
    /// The stress (0 to 100) from which it plays; 101 is never.
    public var from: Int
    /// The share of a bar's 16ths that chug, in percent; the downbeat always
    /// does.
    public var percent: Int
    /// The share of the chugs that ring open instead of muted, in percent.
    public var openPercent: Int
    /// How it sounds, in percent of the synth's defaults.
    public var voice: MusicVoicePatch

    public init(depth: Int, from: Int, percent: Int, openPercent: Int, voice: MusicVoicePatch) {
        self.depth = depth
        self.from = from
        self.percent = percent
        self.openPercent = openPercent
        self.voice = voice
    }
}
