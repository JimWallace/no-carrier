import CarrierCore
import CarrierMusic
import Foundation

/// The stingers: short phrases on the game's events.
extension MusicSynth {
    func play(_ cue: MusicCue) {
        switch cue {
        case .blip: blip()
        case .tick:
            var tick = voice(.sine, 2200, amplitude: 0.05, decay: 0.008, gate: 0.01)
            tick.space = 0.3
            add(tick)
        case .crack: run()
        case .depth: impact()
        case .strike: strike()
        case .knock:
            var knock = voice(.sine, 110, amplitude: 0.22, decay: 0.2, gate: 0.005)
            knock.frequencyTarget = 70
            knock.frequencyGlide = SynthDSP.decay(0.05, rate: rate)
            add(knock)
        case .glitch: stutter()
        case .resolve: resolve()
        case .collapse:
            restUntil = Int.max
            collapse = 0
        case .jackOut: hangUp()
        }
    }

    /// Two notes in the key, like a terminal's beep.
    private func blip() {
        for (index, offset) in chord.suffix(2).enumerated() {
            var blip = voice(
                .square, SynthDSP.frequency(score.root + 48 + offset), amplitude: 0.045, decay: 0.025, gate: 0.01)
            blip.cutoff = 3500
            blip.cutoffTarget = 3500
            blip.pan = 0.3
            blip.space = 0.5
            blip.delay = Int(Float(index) * 0.06 * rate)
            add(blip)
        }
    }

    /// A fast run up the chord.
    private func run() {
        for index in 0..<8 {
            let offset = chord[index % 4] + 36 + 12 * (index / 4)
            var note = voice(.saw, SynthDSP.frequency(score.root + offset), amplitude: 0.05, decay: 0.07, gate: 0.01)
            note.cutoff = 4000
            note.cutoffTarget = 4000
            note.resonance = 1.5
            note.pan = -0.5 + Float(index) / 8
            note.space = 0.6
            note.delay = Int(Float(index) * 0.045 * rate)
            add(note)
        }
    }

    /// A new depth: a low impact, a falling noise, a chord stab.
    private func impact() {
        var boom = voice(.sine, 128, amplitude: 0.4, decay: 0.6, gate: 0.005)
        boom.frequencyTarget = 38
        boom.frequencyGlide = SynthDSP.decay(0.08, rate: rate)
        boom.space = 0.3
        add(boom)
        var wash = voice(.noise, 1, amplitude: 0.16, decay: 0.5, gate: 0.005)
        wash.cutoff = 3000
        wash.cutoffTarget = 100
        wash.cutoffGlide = SynthDSP.decay(0.3, rate: rate)
        wash.space = 0.6
        add(wash)
        for offset in chord {
            var stab = voice(
                .saw, SynthDSP.frequency(score.root + 36 + offset), amplitude: 0.04, decay: 0.3, gate: 0.3)
            stab.second = 1.006
            stab.cutoff = 2500
            stab.cutoffTarget = 300
            stab.cutoffGlide = SynthDSP.decay(0.25, rate: rate)
            stab.resonance = 1.2
            stab.space = 0.7
            add(stab)
        }
    }

    /// The sysop strikes: a distorted blast falling in pitch, and a crack
    /// of noise.
    private func strike() {
        let start = SynthDSP.frequency(score.root + 12)
        var blast = voice(.saw, start, amplitude: 0.12, decay: 0.4, gate: 0.005)
        blast.second = 1.01
        blast.frequencyTarget = start / 8
        blast.frequencyGlide = SynthDSP.decay(0.7, rate: rate)
        blast.cutoff = 1600
        blast.cutoffTarget = 120
        blast.cutoffGlide = SynthDSP.decay(0.35, rate: rate)
        blast.resonance = 3
        blast.drive = 3
        blast.space = 0.35
        add(blast)
        var crack = voice(.noise, 1, amplitude: 0.2, decay: 0.1, gate: 0.005)
        crack.filter = SynthFilter(kind: .bandPass)
        crack.cutoff = 900
        crack.cutoffTarget = 900
        crack.resonance = 0.8
        crack.space = 0.4
        add(crack)
    }

    /// Root: the arrangement clears, and the tonic rings with its third
    /// raised, a major seventh and a ninth, its filter opening slowly, with
    /// a high shimmer over it.
    private func resolve() {
        fadeAll(0.25)
        restUntil = clock + Int(7 * rate)
        let tones = [0, 4, 7, 11, 14]
        for (index, offset) in tones.enumerated() {
            for side: Float in [-1, 1] {
                var tone = voice(
                    .saw, SynthDSP.frequency(score.root + 24 + offset), amplitude: 0.035, attack: 0.9, decay: 2,
                    sustain: 0.8, release: 1.8, gate: 4.6)
                tone.second = 1 + 0.004 * side * Float(1 + index % 2)
                tone.pan = 0.6 * side
                tone.space = 0.8
                tone.cutoff = 300
                tone.cutoffTarget = 3500
                tone.cutoffGlide = SynthDSP.decay(1.6, rate: rate)
                tone.resonance = 1.1
                add(tone)
            }
        }
        for index in 0..<12 {
            let offset = tones[index % tones.count] + 48
            var shimmer = voice(
                .sine, SynthDSP.frequency(score.root + offset), amplitude: 0.03, decay: 0.25, gate: 0.01)
            shimmer.pan = sin(Float(index))
            shimmer.space = 0.9
            shimmer.delay = Int((0.4 + Float(index) * (0.18 + 0.03 * Float(index))) * rate)
            add(shimmer)
        }
        var low = voice(.sine, 96, amplitude: 0.32, decay: 0.9, gate: 0.005)
        low.frequencyTarget = 36
        low.frequencyGlide = SynthDSP.decay(0.1, rate: rate)
        add(low)
    }

    /// Traced, once the tape has stopped: line noise, the carrier tone,
    /// then silence until the drone comes back.
    func finishCollapse() {
        voices.removeAll()
        bedsSilentUntil = clock + Int(4.5 * rate)
        restUntil = bedsSilentUntil
        var line = voice(.noise, 1, amplitude: 0.14, decay: 1, sustain: 1, release: 0.02, gate: 0.35)
        line.filter = SynthFilter(kind: .bandPass)
        line.cutoff = 2500
        line.cutoffTarget = 2500
        line.resonance = 0.8
        add(line)
        var carrier = voice(.sine, 2100, amplitude: 0.06, attack: 0.01, decay: 1, sustain: 1, release: 0.02, gate: 1.55)
        carrier.delay = Int(0.5 * rate)
        add(carrier)
    }

    /// Jacked out: the arrangement fades, the line clicks off.
    private func hangUp() {
        fadeAll(0.35)
        restUntil = clock + Int(2.5 * rate)
        var click = voice(.noise, 1, amplitude: 0.12, decay: 0.004, gate: 0.002)
        click.cutoff = 3000
        click.cutoffTarget = 3000
        add(click)
        for (index, note) in [Float(480), 620].enumerated() {
            var tone = voice(.sine, note, amplitude: 0.025, decay: 1, sustain: 1, release: 0.03, gate: 0.18)
            tone.delay = Int((0.25 + 0.3 * Float(index)) * rate)
            tone.space = 0.4
            add(tone)
        }
    }
}
