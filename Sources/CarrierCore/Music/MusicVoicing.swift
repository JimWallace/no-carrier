/// How a composed chord is voiced.
public enum MusicVoicing: String, Codable, Sendable, Equatable, CaseIterable {
    /// A seventh chord on the scale degree.
    case seventh
    /// A power chord on the scale degree: the root, a perfect fifth, the
    /// octave and the fifth above it, whatever the mode.
    case power
}
