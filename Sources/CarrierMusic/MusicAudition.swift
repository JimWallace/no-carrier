import CarrierCore

/// `--music-audition` in Godot: moods to hold on the music's clock instead
/// of following the game, to hear and record each style on its own.
/// Written `PLACE:STRESS:DEPTH@SECONDS`, the steps joined with commas, for
/// example `map:10:1@0,map:60:3@30,sysop:80:3@60`. A step with no `@` starts
/// at once. A place that is not a `MusicContext` names a style instead,
/// played whether or not any place lists it, so a style can be heard before
/// it is in the game.
public struct MusicAudition: Sendable, Equatable {
    /// One step: from `at` whole seconds into the music, hold `mood`, in
    /// `style` when it names one, else in the style of the mood's place.
    public struct Step: Sendable, Equatable {
        public var at: Int
        public var mood: MusicMood
        public var style: String?

        public init(at: Int, mood: MusicMood, style: String? = nil) {
            self.at = at
            self.mood = mood
            self.style = style
        }
    }

    /// The steps, earliest first.
    public var steps: [Step]

    /// The steps in `text`; nil when it is empty or any step does not read.
    public init?(_ text: String) {
        var steps: [Step] = []
        for item in text.split(separator: ",") {
            let timed = item.split(separator: "@", maxSplits: 1)
            let parts = timed[0].split(separator: ":")
            guard parts.count == 3, !parts[0].isEmpty, let stress = Int(parts[1]), let depth = Int(parts[2])
            else { return nil }
            guard let at = timed.count == 2 ? Int(timed[1]) : 0, at >= 0 else { return nil }
            let place = String(parts[0])
            let context = MusicContext(rawValue: place)
            let mood = MusicMood(stress: stress, depth: depth, context: context ?? .sysop)
            steps.append(Step(at: at, mood: mood, style: context == nil ? place : nil))
        }
        guard !steps.isEmpty else { return nil }
        self.steps = steps.sorted { $0.at < $1.at }
    }

    /// The step to hold at `seconds` into the music: the last that has
    /// started, or the first before any has.
    public func step(at seconds: Int) -> Step? {
        steps.last { $0.at <= seconds } ?? steps.first
    }
}
