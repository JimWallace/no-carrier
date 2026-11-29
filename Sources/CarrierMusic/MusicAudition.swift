import CarrierCore

/// `--music-audition` in Godot: moods to hold on the music's clock instead
/// of following the game, to hear and record each style on its own.
/// Written `CONTEXT:STRESS:DEPTH@SECONDS`, the steps joined with commas, for
/// example `map:10:1@0,map:60:3@30,sysop:80:3@60`. A step with no `@` starts
/// at once.
public struct MusicAudition: Sendable, Equatable {
    /// One step: from `at` whole seconds into the music, hold `mood`.
    public struct Step: Sendable, Equatable {
        public var at: Int
        public var mood: MusicMood

        public init(at: Int, mood: MusicMood) {
            self.at = at
            self.mood = mood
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
            guard parts.count == 3, let context = MusicContext(rawValue: String(parts[0])),
                let stress = Int(parts[1]), let depth = Int(parts[2])
            else { return nil }
            guard let at = timed.count == 2 ? Int(timed[1]) : 0, at >= 0 else { return nil }
            steps.append(Step(at: at, mood: MusicMood(stress: stress, depth: depth, context: context)))
        }
        guard !steps.isEmpty else { return nil }
        self.steps = steps.sorted { $0.at < $1.at }
    }

    /// The mood to hold at `seconds` into the music: the last step that has
    /// started, or the first before any has.
    public func mood(at seconds: Int) -> MusicMood? {
        steps.last { $0.at <= seconds }?.mood ?? steps.first?.mood
    }
}
