public import CarrierCore

/// Composes a track from a seed and `music.json`: the key, mode, chord loop,
/// tempo and the step patterns. It draws from its own PRNG, seeded from the
/// music seed, never from a game state's, so music cannot change a game.
public enum MusicComposer {
    /// The track for `seed`: one of the authored tracks when `music.json`
    /// has any, else a composed one. Nil when the content cannot compose.
    public static func score(seed: UInt64, content: MusicContent) -> MusicScore? {
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "music"))
        if !content.tracks.isEmpty {
            return content.tracks[rng.nextInt(below: content.tracks.count)]
        }
        guard let root = pick(content.roots, &rng), let mode = pick(content.modes, &rng),
            let progression = pick(content.progressions, &rng), let cycle = pick(content.arpCycles, &rng),
            mode.steps.count == 7
        else { return nil }
        let bpm = rng.nextInt(in: content.tempo.minBpm...max(content.tempo.minBpm, content.tempo.maxBpm))
        let arp = arpeggio(cycle: cycle, shape: rng.nextInt(below: 4))
        let arpRests = steps(percent: content.composer.arpRestPercent, &rng)
        let arpRatchets = steps(percent: content.composer.arpRatchetPercent, &rng)
        let bass = pick(content.bassStyles, &rng) ?? .rolling
        let bassAccents = steps(percent: content.composer.bassAccentPercent, &rng)
        let hats = (0..<MusicScore.steps).map { _ in rng.nextInt(below: 100) }
        let metal = steps(percent: content.composer.metalPercent, &rng)
        return MusicScore(
            name: Seed.display(seed), root: root, mode: mode.name,
            chords: progression.map { chord(degree: $0, steps: mode.steps) },
            tenseChords: content.composer.tenseChords, bpm: bpm, arp: arp, arpRests: arpRests,
            arpRatchets: arpRatchets, bass: bass, bassAccents: bassAccents, hats: hats, metal: metal)
    }

    /// A seventh chord on `degree` of the scale, in semitones above the root.
    static func chord(degree: Int, steps: [Int]) -> [Int] {
        [0, 2, 4, 6].map { offset in
            let index = degree + offset
            return steps[index % 7] + 12 * (index / 7)
        }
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
