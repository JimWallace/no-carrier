public import CarrierCore

/// Composes a track from a seed and `music.json`: the style for a place in
/// the game, then the key, mode, chord loop, tempo and step patterns inside
/// it. It draws from its own PRNG, seeded from the music seed, never from a
/// game state's, so music cannot change a game.
///
/// The root is the stream's first draw from the shared roots, so every
/// style composed from one seed is in one key: the map and the fight of a
/// run sound like one piece.
public enum MusicComposer {
    /// The track `context` plays for `seed`. Nil when the context names no
    /// style, or its style cannot compose.
    public static func score(seed: UInt64, context: MusicContext, content: MusicContent) -> MusicScore? {
        guard let style = style(seed: seed, context: context, content: content) else { return nil }
        return score(seed: seed, style: style, roots: content.roots)
    }

    /// The style `context` plays for `seed`: the only one listed, or the
    /// seed's pick among several.
    public static func style(seed: UInt64, context: MusicContext, content: MusicContent) -> MusicStyle? {
        let ids = content.styleIDs(for: context)
        guard ids.count > 1 else { return ids.first.flatMap(content.style) }
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "music/context/" + context.rawValue))
        return content.style(ids[rng.nextInt(below: ids.count)])
    }

    /// The track for `seed` in `style`: one of its authored tracks when it
    /// has any, else a composed one. Nil when the style cannot compose.
    public static func score(seed: UInt64, style: MusicStyle, roots: [Int]) -> MusicScore? {
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "music"))
        if !style.tracks.isEmpty {
            return style.tracks[rng.nextInt(below: style.tracks.count)]
        }
        guard let root = pick(roots, &rng), let mode = pick(style.modes, &rng),
            let progression = pick(style.progressions, &rng), let cycle = pick(style.arpCycles, &rng),
            mode.steps.count == 7
        else { return nil }
        let bpm = rng.nextInt(in: style.tempo.minBpm...max(style.tempo.minBpm, style.tempo.maxBpm))
        let arp = arpeggio(cycle: cycle, shape: rng.nextInt(below: 4))
        let arpRests = steps(percent: style.composer.arpRestPercent, &rng)
        let arpRatchets = steps(percent: style.composer.arpRatchetPercent, &rng)
        let bass = pick(style.bassStyles, &rng) ?? .rolling
        let bassAccents = steps(percent: style.composer.bassAccentPercent, &rng)
        let hats = (0..<MusicScore.steps).map { _ in rng.nextInt(below: 100) }
        let metal = steps(percent: style.composer.metalPercent, &rng)
        // The riff draws last, and only in a style that has one, so a style
        // without one composes exactly what it did before riffs existed.
        var riff: [Int]?
        var riffOpen: [Int]?
        var riffNotes: [[Int?]]?
        if let shape = style.riff {
            if let cells = shape.cells, !cells.isEmpty {
                let bars = [cells[rng.nextInt(below: cells.count)], cells[rng.nextInt(below: cells.count)]]
                riffNotes = bars
                riff = bars[0].indices.filter { bars[0][$0] != nil }
                riffOpen = []
            } else {
                let chugs = [0] + steps(percent: shape.percent, &rng).filter { $0 != 0 }
                riff = chugs
                riffOpen = steps(percent: shape.openPercent, &rng).filter(chugs.contains)
            }
        }
        var bassNotes: [[Int?]]?
        if let cells = style.bassCells, !cells.isEmpty {
            bassNotes = [cells[rng.nextInt(below: cells.count)], cells[rng.nextInt(below: cells.count)]]
        }
        var leadNotes: [[Int?]]?
        if let cells = style.lead?.cells, !cells.isEmpty {
            leadNotes = [cells[rng.nextInt(below: cells.count)], cells[rng.nextInt(below: cells.count)]]
        }
        let voiced: (Int) -> [Int] =
            switch style.voicing ?? .seventh {
            case .seventh: { chord(degree: $0, steps: mode.steps) }
            case .power: { powerChord(degree: $0, steps: mode.steps) }
            }
        return MusicScore(
            name: Seed.display(seed), root: root, mode: mode.name, chords: progression.map(voiced),
            tenseChords: style.composer.tenseChords, bpm: bpm, arp: arp, arpRests: arpRests,
            arpRatchets: arpRatchets, bass: bass, bassAccents: bassAccents, hats: hats, metal: metal, riff: riff,
            riffOpen: riffOpen, riffNotes: riffNotes, bassNotes: bassNotes,
            leadNotes: leadNotes)
    }

    /// A seventh chord on `degree` of the scale, in semitones above the root.
    static func chord(degree: Int, steps: [Int]) -> [Int] {
        [0, 2, 4, 6].map { offset in
            let index = degree + offset
            return steps[index % 7] + 12 * (index / 7)
        }
    }

    /// A power chord on `degree`: its root, a perfect fifth, the octave and
    /// the fifth above, in semitones above the track's root.
    static func powerChord(degree: Int, steps: [Int]) -> [Int] {
        let root = steps[degree % 7] + 12 * (degree / 7)
        return [root, root + 7, root + 12, root + 19]
    }

    /// The arpeggio's cycle in one of four shapes: up, up and down, skipping,
    /// or the root between the others. Each tone is a chord tone plus 4 per
    /// octave.
    static func arpeggio(cycle: Int, shape: Int) -> [Int] {
        (0..<cycle).map { step in
            switch shape {
            case 0: return step % 8
            case 1:
                let turn = max(1, cycle / 2)
                let position = step <= turn ? step : 2 * turn - step
                return max(0, position) % 8
            case 2: return (step * 2) % 8
            default: return step.isMultiple(of: 2) ? 0 : 5 + (step / 2) % 3
            }
        }
    }

    private static func steps(percent: Int, _ rng: inout Xoshiro256StarStar) -> [Int] {
        (0..<MusicScore.steps).filter { _ in rng.nextInt(below: 100) < percent }
    }

    private static func pick<T>(_ items: [T], _ rng: inout Xoshiro256StarStar) -> T? {
        items.isEmpty ? nil : items[rng.nextInt(below: items.count)]
    }
}
