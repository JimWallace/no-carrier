/// A place in the game that plays its own style of music.
public enum MusicContext: String, Codable, Sendable, Equatable, CaseIterable {
    /// The contract map: the planning desk.
    case map
    /// A fight against a neutral machine.
    case fight
    /// A fight against a sysop's machine or the root: the boss.
    case sysop
    /// The breach.
    case breach
    /// The crack run.
    case crack
}

/// The styles one place in the game draws from. With more than one, the
/// music seed picks.
public struct MusicContextStyles: Codable, Sendable, Equatable {
    public var context: MusicContext
    public var styles: [String]

    public init(context: MusicContext, styles: [String]) {
        self.context = context
        self.styles = styles
    }
}
