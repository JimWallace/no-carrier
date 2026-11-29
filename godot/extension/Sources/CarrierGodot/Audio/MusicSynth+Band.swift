import CarrierCore
import CarrierMusic
import Foundation

/// The band: a written riff on guitars, a written bass line, and a rock
/// kit. The guitar is an amplifier into a cabinet (distort, then filter),
/// with the root and the fifth through one amplifier so they grind against
/// each other, and two takes panned apart. Where the notes fall is the
/// track's written bars (`music.json`, `riff.cells` and `bassCells`).
extension MusicSynth {
    /// Steps from `step` to the next note in `bar`, or to the bar's end.
    static func gap(_ bar: [Int?], after step: Int) -> Int {
        let next = bar.indices.first { $0 > step && bar[$0] != nil } ?? bar.count
        return max(1, next - step)
    }

    /// The written riff: a one-step note is a palm-muted chug, a longer one
    /// rings, and a ringing root adds the octave above. In a breakdown the
    /// downbeat rings through the bar.
    func writtenRiff(step: Int, gain: Float, shape: MusicRiff, resting: Bool, bars: [[Int?]]) {
        let bar = bars[self.bar % bars.count]
        guard step < bar.count, let interval = bar[step], !resting || step == 0 else { return }
        let sound = shape.voice
        let gap = resting ? MusicScore.steps : Self.gap(bar, after: step)
        let ringing = gap >= 2
        let note = score.root + 12 + 12 * sound.octave + (chord.first ?? 0) + interval
        let length = stepSeconds * Float(gap) * (ringing ? 0.95 : 0.6)
        var notes: [(note: Int, level: Float)] = [(note, 1)]
        if ringing && interval == 0 { notes.append((note + 12, 0.5)) }
        for (pitch, level) in notes {
            for (side, detune) in [(Float(-1), Float(0.997)), (1, 1.003)] {
                var take = voice(
                    Self.wave(sound.wave), SynthDSP.frequency(pitch) * detune,
                    amplitude: (ringing ? 0.05 : 0.06) * level * gain * Self.share(sound.level),
                    attack: 0.003 * Self.share(sound.attack), decay: (ringing ? 1.2 : 0.11) * Self.share(sound.decay),
                    sustain: ringing ? 0.75 : 0.15, release: ringing ? 0.12 : 0.03, gate: length)
                // The fifth, through the same amplifier.
                take.second = 1.4983
                take.driveFirst = true
                take.drive = 14 * Self.share(sound.drive)
                take.bias = 0.25
                take.cutoff = (ringing ? 3600 : 1700) * Self.share(sound.bright)
                take.cutoffTarget = take.cutoff
                take.resonance = 1.25
                take.pan = 0.7 * side
                take.space = min(1, 0.15 * Self.share(sound.space))
                add(take)
            }
        }
    }

    /// The lead theme: the hook, an octave over the bass, each note held
    /// to the next with a touch of detune, and sent to the delay so it
    /// echoes in the tempo.
    func lead(step: Int, gain: Float, shape: MusicLead, bar: [Int?]) {
        guard step < bar.count, let tone = bar[step], !chord.isEmpty else { return }
        let sound = shape.voice
        let note = score.root + 24 + 12 * sound.octave + chord[tone % 4] + 12 * (tone / 4)
        let length = stepSeconds * Float(Self.gap(bar, after: step)) * 0.92
        var lead = voice(
            Self.wave(sound.wave), SynthDSP.frequency(note), amplitude: 0.07 * gain * Self.share(sound.level),
            attack: 0.01 * Self.share(sound.attack), decay: 0.4 * Self.share(sound.decay), sustain: 0.6,
            release: 0.15, gate: length)
        lead.second = 1.003
        lead.width = 0.35
        lead.cutoff = 2400 * Self.share(sound.bright)
        lead.cutoffTarget = lead.cutoff
        lead.resonance = 1.1
        lead.space = min(1, 0.5 * Self.share(sound.space))
        lead.ducks = true
        add(lead)
    }

    /// The written bass: a gritty, driven saw and a clean sine an octave
    /// under it, each note held to the next.
    func writtenBass(step: Int, gain: Float, bars: [[Int?]]) {
        let bar = bars[self.bar % bars.count]
        guard step < bar.count, let interval = bar[step] else { return }
        let sound = patch.bass
        let note = score.root + 12 * sound.octave + (chord.first ?? 0) + interval
        let length = stepSeconds * Float(Self.gap(bar, after: step)) * 0.9
        let level = gain * Self.share(sound.level)
        var grit = voice(
            Self.wave(sound.wave), SynthDSP.frequency(note), amplitude: 0.09 * level,
            attack: 0.003 * Self.share(sound.attack), decay: 0.25 * Self.share(sound.decay), sustain: 0.7,
            release: 0.05, gate: length)
        grit.second = 1.002
        grit.driveFirst = true
        grit.drive = 6 * Self.share(sound.drive)
        grit.bias = 0.15
        grit.cutoff = 1300 * Self.share(sound.bright)
        grit.cutoffTarget = grit.cutoff
        grit.resonance = 1
        grit.ducks = true
        add(grit)
        var sub = voice(
            .sine, SynthDSP.frequency(note - 12), amplitude: 0.12 * level, attack: 0.003, decay: 0.3, sustain: 0.8,
            release: 0.05, gate: length)
        sub.ducks = true
        add(sub)
    }

    /// The rock kit: kick and snare on 2 and 4, a busier kick with the
    /// stress, a crash opening each 8-bar phrase and a fill closing it.
    func rockDrums(step: Int, gain: Float) {
        let stressPercent = Int(stress)
        let place = bar % 8
        if step == 0 && place == 0 && bar > 0 { crash(gain: gain) }
        if place == 7 && step >= 8 {
            fill(step: step, gain: gain, variant: (bar / 8) % 2)
            return
        }
        let kicks: [Int] =
            stressPercent >= 80
            ? [0, 2, 7, 8, 10, 11] : (stressPercent >= arrangement.floorFrom ? [0, 3, 8, 10] : [0, 8, 10])
        if kicks.contains(step) {
            rockKick(amplitude: (step.isMultiple(of: 8) ? 0.42 : 0.32) * gain * Self.share(patch.kit.kick))
        }
        if stressPercent >= arrangement.backbeatFrom {
            if step == 4 || step == 12 { rockSnare(gain: gain * Self.share(patch.kit.snare)) }
            if step == 14 && stressPercent >= 70 { rockSnare(gain: 0.35 * gain * Self.share(patch.kit.snare)) }
        }
        if stressPercent >= 50 && patch.kit.metal > 0 && score.metal.contains(step) { metalHit(gain: gain) }
    }

    /// A fill over the bar's second half: snare hits then the toms down,
    /// or the toms down to a snare flam, with the kick under it.
    private func fill(step: Int, gain: Float, variant: Int) {
        let snare = gain * Self.share(patch.kit.snare)
        let kick = gain * Self.share(patch.kit.kick)
        if step == 8 || step == 12 { rockKick(amplitude: 0.38 * kick) }
        let pattern: [Int: Int] =
            variant == 0
            ? [8: 0, 9: 0, 10: 1, 11: 1, 12: 2, 13: 2, 14: 3, 15: 3]
            : [8: 1, 10: 1, 11: 2, 12: 2, 13: 3, 14: 0, 15: 0]
        guard let hit = pattern[step] else { return }
        if hit == 0 {
            rockSnare(gain: (step % 2 == 1 ? 0.6 : 1) * snare)
        } else {
            tom(index: hit, gain: gain * Self.share(patch.kit.snare))
        }
    }

    /// A kick with a beater's click on top of the body.
    func rockKick(amplitude: Float) {
        var body = voice(.sine, 150, amplitude: amplitude, decay: 0.32, gate: 0.005)
        body.frequencyTarget = 52
        body.frequencyGlide = SynthDSP.decay(0.04, rate: rate)
        body.drive = 2.2
        add(body)
        var click = voice(.noise, 1, amplitude: amplitude * 0.35, decay: 0.012, gate: 0.003)
        click.filter = SynthFilter(kind: .bandPass)
        click.cutoff = 3500
        click.cutoffTarget = 3500
        click.resonance = 0.8
        add(click)
        duck(min(0.75, amplitude * 2.2))
    }

    /// A snare with a shell (two tones), the wires (a long bright noise) and
    /// the stick's crack, sent to the room.
    func rockSnare(gain: Float) {
        var shell = voice(.sine, 196, amplitude: 0.22 * gain, decay: 0.07, gate: 0.005)
        shell.frequencyTarget = 170
        shell.frequencyGlide = SynthDSP.decay(0.05, rate: rate)
        shell.space = 0.25
        add(shell)
        var ring = voice(.sine, 330, amplitude: 0.1 * gain, decay: 0.05, gate: 0.005)
        ring.space = 0.25
        add(ring)
        var wires = voice(.noise, 1, amplitude: 0.32 * gain, decay: 0.2, gate: 0.005)
        wires.filter = SynthFilter(kind: .bandPass)
        wires.cutoff = 4200
        wires.cutoffTarget = 4200
        wires.resonance = 0.6
        wires.space = 0.45
        add(wires)
        var crack = voice(.noise, 1, amplitude: 0.18 * gain, decay: 0.03, gate: 0.003)
        crack.filter = SynthFilter(kind: .bandPass)
        crack.cutoff = 1800
        crack.cutoffTarget = 1800
        crack.space = 0.3
        add(crack)
    }

    /// A tom: high (0) to floor (3), a pitched drop with a stick's tap.
    private func tom(index: Int, gain: Float) {
        let pitch: Float = [196, 147, 110, 82][min(max(index, 0), 3)]
        var shell = voice(.sine, pitch * 1.5, amplitude: 0.32 * gain, decay: 0.35, gate: 0.005)
        shell.frequencyTarget = pitch
        shell.frequencyGlide = SynthDSP.decay(0.06, rate: rate)
        shell.drive = 1.5
        shell.pan = 0.5 - Float(index) * 0.33
        shell.space = 0.35
        add(shell)
        var tap = voice(.noise, 1, amplitude: 0.08 * gain, decay: 0.02, gate: 0.003)
        tap.filter = SynthFilter(kind: .bandPass)
        tap.cutoff = 1200
        tap.cutoffTarget = 1200
        tap.pan = shell.pan
        add(tap)
    }

    /// A crash cymbal, opening a phrase.
    func crash(gain: Float) {
        var crash = voice(.noise, 1, amplitude: 0.08 * gain, decay: 1.6, gate: 0.01)
        crash.filter = SynthFilter(kind: .highPass)
        crash.cutoff = 5000
        crash.cutoffTarget = 5000
        crash.resonance = 0.7
        crash.space = 0.5
        add(crash)
    }
}
