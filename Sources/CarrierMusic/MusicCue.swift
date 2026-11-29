/// A short phrase the music plays on an event, on the next 16th.
public enum MusicCue: String, Sendable, Equatable, CaseIterable {
    /// Two notes in the key: a program ran, the password lost strength.
    case blip
    /// A soft click: a symbol placed in a slot.
    case tick
    /// A run up the chord: the password cracked, a layer breached.
    case crack
    /// An impact and a chord stab: a new depth, a node captured.
    case depth
    /// A low blast falling in pitch: the sysop or the ICE struck.
    case strike
    /// A soft low knock: a move that only watches.
    case knock
    /// A stutter: a program failed, the code scrambled.
    case glitch
    /// The major resolve: root, a won run, a contract complete.
    case resolve
    /// Tape-stop, line noise, the carrier tone: traced.
    case collapse
    /// The filter closes and the line hangs up.
    case jackOut
}
