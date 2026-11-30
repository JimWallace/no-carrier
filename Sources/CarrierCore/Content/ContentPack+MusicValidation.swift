extension ContentPack {
    /// `music.json`: every place in the game names styles that exist,
    /// every choice a seed can make in a style must give a playable track,
    /// and every authored track must be one.
    public func validateMusic(_ music: MusicContent) -> [ContentError] {
        var errors: [ContentError] = []
        if music.roots.isEmpty { errors.append(.emptyList(field: "music.roots")) }
        if music.styles.isEmpty { errors.append(.emptyList(field: "music.styles")) }
        for root in music.roots where !(24...52).contains(root) {
            errors.append(.invalidValue(field: "music.roots", reason: "\(root) is not a bass note (24 to 52)"))
        }
        if !(0...100).contains(music.moods.blowFromPercent) || !(0...100).contains(music.moods.imminentFrom) {
            errors.append(.invalidValue(field: "music.moods", reason: "percents 0 to 100"))
        }
        if let breach {
            for role in music.moods.regionFightRoles where breach.role(role) == nil {
                errors.append(
                    .invalidValue(field: "music.moods.regionFightRoles", reason: "no breach role \"\(role)\""))
            }
        }
        errors += duplicates(music.styles.map(\.id), kind: "music style")
        errors += duplicates(music.contexts.map(\.context.rawValue), kind: "music context")
        for context in MusicContext.allCases {
            let ids = music.styleIDs(for: context)
            if ids.isEmpty { errors.append(.emptyList(field: "music.contexts.\(context.rawValue)")) }
            for id in ids where music.style(id) == nil {
                errors.append(.invalidValue(field: "music.contexts.\(context.rawValue)", reason: "no style \"\(id)\""))
            }
        }
        for style in music.styles {
            errors += validateStyle(style)
        }
        return errors
    }

    private func validateStyle(_ style: MusicStyle) -> [ContentError] {
        let field = "music.styles.\(style.id)"
        var errors: [ContentError] = []
        if style.modes.isEmpty { errors.append(.emptyList(field: "\(field).modes")) }
        if style.progressions.isEmpty { errors.append(.emptyList(field: "\(field).progressions")) }
        if style.arpCycles.isEmpty { errors.append(.emptyList(field: "\(field).arpCycles")) }
        if style.bassStyles.isEmpty { errors.append(.emptyList(field: "\(field).bassStyles")) }
        errors += duplicates(style.modes.map(\.name), kind: "music mode")
        errors += duplicates(style.tracks.map(\.name), kind: "music track")
        for mode in style.modes
        where mode.steps.count != 7 || mode.steps.first != 0 || mode.steps != mode.steps.sorted() {
            errors.append(.invalidValue(field: "\(field).modes.\(mode.name)", reason: "seven rising steps from 0"))
        }
        for (index, progression) in style.progressions.enumerated()
        where progression.isEmpty || progression.contains(where: { !(0...6).contains($0) }) {
            errors.append(.invalidValue(field: "\(field).progressions[\(index)]", reason: "degrees 0 to 6"))
        }
        for cycle in style.arpCycles where !(1...MusicScore.steps).contains(cycle) {
            errors.append(
                .invalidValue(field: "\(field).arpCycles", reason: "\(cycle) is not 1 to \(MusicScore.steps)"))
        }
        let tempo = style.tempo
        if tempo.minBpm < 40 || tempo.maxBpm < tempo.minBpm || tempo.maxBpm > 200 {
            errors.append(.invalidValue(field: "\(field).tempo", reason: "40 to 200 BPM, the lower end first"))
        }
        if !(0...100).contains(tempo.stressBoostPercent) {
            errors.append(.invalidValue(field: "\(field).tempo.stressBoostPercent", reason: "0 to 100"))
        }
        let composer = style.composer
        let odds = [
            composer.arpRestPercent, composer.arpRatchetPercent, composer.bassAccentPercent, composer.metalPercent,
        ]
        if odds.contains(where: { !(0...100).contains($0) }) || composer.tenseChords.isEmpty {
            errors.append(.invalidValue(field: "\(field).composer", reason: "percents 0 to 100 and a tense loop"))
        }
        errors += validateArrangement(style.arrangement, field: "\(field).arrangement")
        errors += validatePatch(style.patch, field: "\(field).patch")
        errors += validateWritten(style, field: field)
        let phrasing = style.phrasing
        if phrasing.bars < 2 || phrasing.breakdownBars < 0 || phrasing.breakdownBars >= phrasing.bars
            || phrasing.buildBars < 0 || phrasing.buildBars > phrasing.breakdownBars
            || !(0...101).contains(phrasing.breakdownsBelow)
        {
            errors.append(
                .invalidValue(
                    field: "\(field).phrasing",
                    reason: "2 or more bars, a shorter breakdown, a build within it, stress 0 to 101"))
        }
        for track in style.tracks {
            errors += validateTrack(track, field: "\(field).tracks.\(track.name)")
        }
        return errors
    }

    /// The riff, the lead and the written bass bars of `style`.
    private func validateWritten(_ style: MusicStyle, field: String) -> [ContentError] {
        var errors: [ContentError] = []
        if let riff = style.riff {
            let ranged =
                (0...3).contains(riff.depth) && (0...101).contains(riff.from)
                && (0...100).contains(riff.percent) && (0...100).contains(riff.openPercent)
                && riff.voice.percents.allSatisfy { (0...400).contains($0) } && (-2...2).contains(riff.voice.octave)
            if !ranged {
                errors.append(
                    .invalidValue(
                        field: "\(field).riff",
                        reason: "depth 0 to 3, stress 0 to 101, percents 0 to 100, voice percents 0 to 400"))
            }
            if riff.bassDoubles == true && riff.cells == nil {
                errors.append(
                    .invalidValue(field: "\(field).riff.bassDoubles", reason: "the bass doubles written cells only"))
            }
            if let cells = riff.cells, !Self.cellsAreBars(cells, startOnDownbeat: true) {
                errors.append(
                    .invalidValue(
                        field: "\(field).riff.cells",
                        reason: "bars of 16 steps, a note on the first, notes 0 to 24 above the chord"))
            }
        }
        if let lead = style.lead {
            let ranged =
                (0...3).contains(lead.depth) && (0...101).contains(lead.from)
                && lead.voice.percents.allSatisfy { (0...400).contains($0) } && (-2...2).contains(lead.voice.octave)
            if !ranged || !Self.cellsAreBars(lead.cells, startOnDownbeat: false, highest: 11) {
                errors.append(
                    .invalidValue(
                        field: "\(field).lead",
                        reason: "depth 0 to 3, stress 0 to 101, bars of 16 steps of chord tones 0 to 11"))
            }
        }
        if let cells = style.bassCells, !Self.cellsAreBars(cells, startOnDownbeat: false) {
            errors.append(
                .invalidValue(field: "\(field).bassCells", reason: "bars of 16 steps, notes 0 to 24 above the chord"))
        }
        return errors
    }

    /// Written bars: at least one, each 16 steps of rests or notes from 0 to
    /// `highest` with at least one note, and a note on the downbeat when
    /// asked.
    static func cellsAreBars(_ cells: [[Int?]], startOnDownbeat: Bool, highest: Int = 24) -> Bool {
        !cells.isEmpty
            && cells.allSatisfy { bar in
                bar.count == MusicScore.steps && bar.contains { $0 != nil }
                    && bar.allSatisfy { note in note.map { (0...highest).contains($0) } ?? true }
                    && (!startOnDownbeat || bar.first.flatMap(\.self) != nil)
            }
    }

    /// Each percent 0 to 400, and each voice within two octaves.
    private func validatePatch(_ patch: MusicPatch, field: String) -> [ContentError] {
        let voices = [patch.pad, patch.arp, patch.bass]
        let percents = voices.flatMap(\.percents) + patch.kit.percents
        guard percents.allSatisfy({ (0...400).contains($0) }), voices.allSatisfy({ (-2...2).contains($0.octave) })
        else {
            return [.invalidValue(field: field, reason: "percents 0 to 400, octaves -2 to 2")]
        }
        return []
    }

    private func validateArrangement(_ arrangement: MusicArrangement, field: String) -> [ContentError] {
        var errors: [ContentError] = []
        let depths = [arrangement.arpDepth, arrangement.bassDepth, arrangement.beatDepth]
        if depths.contains(where: { !(0...3).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "depths are 0 to 3"))
        }
        let percents = [
            arrangement.chordEveryBarFrom, arrangement.drivingFrom, arrangement.backbeatFrom, arrangement.floorFrom,
            arrangement.tenseFrom, arrangement.pulseFrom, arrangement.glitchFrom, arrangement.glitchPercentAtMax,
            arrangement.hatDensity.low, arrangement.hatDensity.high,
        ]
        if percents.contains(where: { !(0...100).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "stress and percents are 0 to 100"))
        }
        let cutoff = arrangement.cutoffHz
        if cutoff.low < 100 || cutoff.high < cutoff.low || cutoff.high > 12000 {
            errors.append(.invalidValue(field: "\(field).cutoffHz", reason: "100 to 12000 Hz, low first"))
        }
        return errors
    }

    private func validateTrack(_ track: MusicScore, field: String) -> [ContentError] {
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
        let steps =
            track.arpRests + track.arpRatchets + track.bassAccents + track.metal + (track.riff ?? [])
            + (track.riffOpen ?? [])
        if steps.contains(where: { !(0..<MusicScore.steps).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "steps are 0 to \(MusicScore.steps - 1)"))
        }
        let written = [track.riffNotes, track.bassNotes].compactMap(\.self)
        let leadOK = track.leadNotes.map { Self.cellsAreBars($0, startOnDownbeat: false, highest: 11) } ?? true
        if !leadOK || written.contains(where: { !Self.cellsAreBars($0, startOnDownbeat: false) }) {
            errors.append(
                .invalidValue(
                    field: field, reason: "written bars are 16 steps, notes 0 to 24, lead chord tones 0 to 11"))
        }
        if track.hats.count != MusicScore.steps || track.hats.contains(where: { !(0...99).contains($0) }) {
            errors.append(.invalidValue(field: field, reason: "one hat weight per step, 0 to 99"))
        }
        return errors
    }
}
