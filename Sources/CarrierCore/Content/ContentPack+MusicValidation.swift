extension ContentPack {
    /// `music.json`: every choice a seed can make must give a playable
    /// track, and every authored track must be one.
    public func validateMusic(_ music: MusicContent) -> [ContentError] {
        var errors: [ContentError] = []
        if music.roots.isEmpty { errors.append(.emptyList(field: "music.roots")) }
        if music.modes.isEmpty { errors.append(.emptyList(field: "music.modes")) }
        if music.progressions.isEmpty { errors.append(.emptyList(field: "music.progressions")) }
        if music.arpCycles.isEmpty { errors.append(.emptyList(field: "music.arpCycles")) }
        if music.bassStyles.isEmpty { errors.append(.emptyList(field: "music.bassStyles")) }
        errors += duplicates(music.modes.map(\.name), kind: "music mode")
        errors += duplicates(music.tracks.map(\.name), kind: "music track")
        for root in music.roots where !(24...52).contains(root) {
            errors.append(.invalidValue(field: "music.roots", reason: "\(root) is not a bass note (24 to 52)"))
        }
        for mode in music.modes
        where mode.steps.count != 7 || mode.steps.first != 0 || mode.steps != mode.steps.sorted() {
            errors.append(
                .invalidValue(field: "music.modes.\(mode.name)", reason: "seven rising steps from 0"))
        }
        for (index, progression) in music.progressions.enumerated()
        where progression.isEmpty || progression.contains(where: { !(0...6).contains($0) }) {
            errors.append(.invalidValue(field: "music.progressions[\(index)]", reason: "degrees 0 to 6"))
        }
        for cycle in music.arpCycles where !(1...MusicScore.steps).contains(cycle) {
            errors.append(.invalidValue(field: "music.arpCycles", reason: "\(cycle) is not 1 to \(MusicScore.steps)"))
        }
        let tempo = music.tempo
        if tempo.minBpm < 40 || tempo.maxBpm < tempo.minBpm || tempo.maxBpm > 200 {
            errors.append(.invalidValue(field: "music.tempo", reason: "40 to 200 BPM, the lower end first"))
        }
        let composer = music.composer
        let odds = [
            composer.arpRestPercent, composer.arpRatchetPercent, composer.bassAccentPercent, composer.metalPercent,
            music.moods.blowFromPercent, music.moods.imminentFrom,
        ]
        if odds.contains(where: { !(0...100).contains($0) }) || composer.tenseChords.isEmpty {
            errors.append(.invalidValue(field: "music.composer", reason: "percents 0 to 100 and a tense loop"))
        }
        if !(0...100).contains(tempo.stressBoostPercent) {
            errors.append(.invalidValue(field: "music.tempo.stressBoostPercent", reason: "0 to 100"))
        }
        errors += validateArrangement(music.arrangement)
        let phrasing = music.phrasing
        if phrasing.bars < 2 || phrasing.breakdownBars < 0 || phrasing.breakdownBars >= phrasing.bars
            || phrasing.buildBars < 0 || phrasing.buildBars > phrasing.breakdownBars
            || !(0...101).contains(phrasing.breakdownsBelow)
        {
            errors.append(
                .invalidValue(
                    field: "music.phrasing",
                    reason: "2 or more bars, a shorter breakdown, a build within it, stress 0 to 101"))
        }
        for track in music.tracks {
            errors += validateTrack(track)
        }
        return errors
    }

    private func validateArrangement(_ arrangement: MusicArrangement) -> [ContentError] {
        var errors: [ContentError] = []
        let depths = [arrangement.arpDepth, arrangement.bassDepth, arrangement.beatDepth]
        if depths.contains(where: { !(0...3).contains($0) }) {
            errors.append(.invalidValue(field: "music.arrangement", reason: "depths are 0 to 3"))
        }
        let percents = [
            arrangement.chordEveryBarFrom, arrangement.drivingFrom, arrangement.backbeatFrom, arrangement.floorFrom,
            arrangement.tenseFrom, arrangement.pulseFrom, arrangement.glitchFrom, arrangement.glitchPercentAtMax,
            arrangement.hatDensity.low, arrangement.hatDensity.high,
        ]
        if percents.contains(where: { !(0...100).contains($0) }) {
            errors.append(.invalidValue(field: "music.arrangement", reason: "stress and percents are 0 to 100"))
        }
        let cutoff = arrangement.cutoffHz
        if cutoff.low < 100 || cutoff.high < cutoff.low || cutoff.high > 12000 {
            errors.append(.invalidValue(field: "music.arrangement.cutoffHz", reason: "100 to 12000 Hz, low first"))
        }
        return errors
    }

    private func validateTrack(_ track: MusicScore) -> [ContentError] {
        let field = "music.tracks.\(track.name)"
        var errors: [ContentError] = []
        let chordsOK =
            !track.chords.isEmpty && !track.tenseChords.isEmpty
            && (track.chords + track.tenseChords).allSatisfy {
                $0.count == 4 && $0.allSatisfy { (0...36).contains($0) }
            }
        if !chordsOK {
            errors.append(.invalidValue(field: field, reason: "chords are four notes, 0 to 36 above the root"))
        }
        if !(24...52).contains(track.root) || !(40...200).contains(track.bpm) {
            errors.append(.invalidValue(field: field, reason: "root 24 to 52, 40 to 200 BPM"))
        }
        if track.arp.isEmpty || track.arp.contains(where: { !(0...11).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "arp tones are 0 to 11"))
        }
        let steps = track.arpRests + track.arpRatchets + track.bassAccents + track.metal
        if steps.contains(where: { !(0..<MusicScore.steps).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "steps are 0 to \(MusicScore.steps - 1)"))
        }
        if track.hats.count != MusicScore.steps || track.hats.contains(where: { !(0...99).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "one hat weight per step, 0 to 99"))
        }
        return errors
    }
}
