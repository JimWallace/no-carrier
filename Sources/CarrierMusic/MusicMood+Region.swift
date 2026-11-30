public import CarrierCore

extension MusicMood {
    /// The region breach (addendum 05), a contest with the sysop over the
    /// server's regions. A server whose role is one of `regionFightRoles`
    /// (`music.json`; the kiosk) is a fight; any other is the sysop's own
    /// fight, the boss.
    ///
    /// The stress is the window's clock, raised by each region the player
    /// is short of the `hold` they need (and the alarm, where the server has
    /// one), so it climbs as the window closes and hardest from behind. The
    /// depth is the larger of the regions held and the clock (0 to 3 over
    /// the window), and at least 1 (the contest has begun), so the
    /// arrangement fills in over the contest. The blow to come is the
    /// window's last turn while the player is still short.
    public static func region(
        _ state: BreachState, engine: BreachEngine, contest: BreachContest, moods: MusicMoodThresholds
    ) -> MusicMood {
        let context: MusicContext = moods.regionFightRoles.contains(state.server.roleID) ? .fight : .sysop
        let scene: MusicScene =
            switch state.outcome {
            case nil: .playing
            case .rooted: .won
            case .traced, .timeUp: .lost
            case .jackedOut: .gone
            }
        let clock = percent(min(state.turn, contest.window), of: contest.window)
        let held = engine.heldRegions(state).count
        let short = max(0, contest.hold - held)
        let alarm = engine.alarmCounts(state) ? percent(state.alarm, of: engine.content.alarm.max) : 0
        let stress = max(alarm, clock * 60 / 100 + short * clock * 20 / 100)
        let depth = max(1, held, clock * 3 / 100)
        let lastTurn = state.turn >= contest.window
        return MusicMood(
            stress: stress, depth: depth, imminent: !state.isOver && lastTurn && short > 0, scene: scene,
            context: context)
    }
}

extension MusicCue {
    /// The phrases for a region breach's events, in order: the player's
    /// programs land as blips and the sysop's cards as knocks; a program
    /// deleted, a trap sprung or a trait firing strikes; ICE deleted or
    /// taken cracks; a rule or a trait coming to light ticks. The window
    /// closing has none: the ending follows it.
    public static func region(_ events: [BreachEvent]) -> [MusicCue] {
        events.compactMap { event in
            switch event {
            case .programRun, .grew: .blip
            case .iceUp, .weakened, .trapSet: .knock
            case .programDeleted, .trapSprung, .traitFired: .strike
            case .iceDeleted, .iceStolen: .crack
            case .ruleRevealed, .traitFound, .rigLearned: .tick
            case .ended(.rooted, _): .resolve
            case .ended(.traced, _), .ended(.timeUp, _): .collapse
            case .ended(.jackedOut, _): .jackOut
            default: nil
            }
        }
    }
}
