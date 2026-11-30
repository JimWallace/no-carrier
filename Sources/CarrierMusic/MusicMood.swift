public import CarrierCore

/// What the music should feel like now, read from a game state: how hard
/// the line is pressed, how deep the player is, and whether a blow is
/// coming at the end of the turn. A frontend's synth follows it; the rules
/// never see it.
public struct MusicMood: Sendable, Equatable {
    /// 0 to 100: the alarm, or the trace.
    public var stress: Int
    /// 0 to 3: how much of the arrangement plays.
    public var depth: Int
    /// The sysop (or the line) strikes when this turn ends.
    public var imminent: Bool
    public var scene: MusicScene
    /// The place in the game, which picks the style.
    public var context: MusicContext

    public init(
        stress: Int, depth: Int, imminent: Bool = false, scene: MusicScene = .playing,
        context: MusicContext = .breach
    ) {
        self.stress = min(max(stress, 0), 100)
        self.depth = min(max(depth, 0), 3)
        self.imminent = imminent
        self.scene = scene
        self.context = context
    }

    /// `value` as a percent of `max`, rounding down; 0 when `max` is not
    /// positive.
    static func percent(_ value: Int, of max: Int) -> Int {
        max > 0 ? value * 100 / max : 0
    }
}

/// Where the player is, for the music.
public enum MusicScene: String, Sendable, Equatable {
    /// In the middle of it.
    case playing
    /// A reward, an upgrade, a pause between servers: calm.
    case between
    /// Root, a crack run won, a contract complete.
    case won
    /// Traced, flatlined, a run lost.
    case lost
    /// Jacked out or logged out: safe, nothing won.
    case gone
}
