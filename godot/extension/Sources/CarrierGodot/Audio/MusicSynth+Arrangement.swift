import CarrierCore
import CarrierMusic
import Foundation

/// The arrangement: which layers play on each 16th, and how. The numbers
/// here are the sound (envelopes, levels, filters); where each part comes
/// in, and how the stress moves it, is `music.json`.
extension MusicSynth {
    /// The stress as 0 to 1.
    private var tension: Float { stress / 100 }

    func sequence(step: Int) {
        let stressPercent = Int(stress)
        let beat = layer(arrangement.beatDepth)
        // The phrase only shapes the track once the beat plays: a breakdown
        // drops the drums, the hats and the bass, and leaves the arpeggio,
        // the pads and the drone, so the drop lands.
        let resting = beat > 0.01 && (section == .breakdown || section == .build)
        let driving = stressPercent >= arrangement.drivingFrom
        let arp = layer(arrangement.arpDepth)
        if arp > 0.01 {
            arpeggio(step: step, gain: arp, driving: driving)
            if step.isMultiple(of: 4) && stressPercent < arrangement.drivingFrom { tick(step: step, gain: arp) }
        }
        let bass = layer(arrangement.bassDepth)
        if bass > 0.01 && !resting {
            self.bass(step: step, gain: bass, driving: driving)
            hats(step: step, gain: bass, driving: driving)
        }
        if beat > 0.01 {
            switch section {
            case .groove: drums(step: step, gain: beat)
            case .drop:
                if step == 0 { drop(gain: beat) }
                drums(step: step, gain: beat)
            case .breakdown: break
            case .build: build(step: step, gain: beat)
            }
        }
        if stressPercent >= arrangement.pulseFrom && (step == 0 || step == 8) { pulse() }
        glitches(step: step)
    }

    /// The drop: a crash and a low brass swell under the first kick.
    private func drop(gain: Float) {
        var crash = voice(.noise, 1, amplitude: 0.09 * gain, decay: 1.4, gate: 0.01)
        crash.filter = SynthFilter(kind: .highPass)
        crash.cutoff = 4200
        crash.cutoffTarget = 4200
        crash.resonance = 0.7
        crash.space = 0.55
        add(crash)
        swell(gain: gain)
    }

    /// The swell: the root, fifth and octave on detuned saws, low and dark,
    /// its filter opening over a bar and closing as it fades.
    func swell(gain: Float) {
        let bar = stepSeconds * Float(MusicScore.steps)
        let root = score.root + 12 + (chord.first ?? 0)
        for (index, offset) in [0, 7, 12].enumerated() {
            for side: Float in [-1, 1] {
                var brass = voice(
                    .saw, SynthDSP.frequency(root + offset), amplitude: 0.055 * gain, attack: 0.12, decay: 1.2,
                    sustain: 0.7, release: 1.4, gate: bar * 1.2)
                brass.second = 1 + 0.004 * side * Float(1 + index)
                brass.pan = 0.4 * side
                brass.space = 0.45
                brass.cutoff = 180
                brass.cutoffTarget = 1400 + 900 * tension
                brass.cutoffGlide = SynthDSP.decay(bar * 0.35, rate: rate)
                brass.resonance = 1.1
                brass.drive = 1.6
                brass.ducks = true
                add(brass)
            }
        }
    }

    /// The build: a snare roll that thickens over the bar (8ths, then 16ths)
    /// and rises in pitch and level, with noise sweeping up behind it.
    private func build(step: Int, gain: Float) {
        let rise = Float(step + 1) / Float(MusicScore.steps)
        if step == 0 {
            var sweep = voice(
                .noise, 1, amplitude: 0.05 * gain, attack: stepSeconds * 14, decay: 0.1, sustain: 1, release: 0.05,
                gate: stepSeconds * Float(MusicScore.steps))
            sweep.filter = SynthFilter(kind: .bandPass)
            sweep.cutoff = 400
            sweep.cutoffTarget = 7000
            sweep.cutoffGlide = SynthDSP.decay(stepSeconds * 7, rate: rate)
            sweep.resonance = 2.5
            sweep.space = 0.5
            add(sweep)
        }
        guard step >= 8 || step.isMultiple(of: 2) else { return }
        var roll = voice(.noise, 1, amplitude: (0.06 + 0.16 * rise) * gain, decay: 0.07, gate: 0.005)
        roll.filter = SynthFilter(kind: .bandPass)
        roll.cutoff = 1400 + 1600 * rise
        roll.cutoffTarget = roll.cutoff
        roll.resonance = 0.8
        roll.space = 0.35
        add(roll)
    }

    /// The pad: each chord tone twice, detuned apart left and right, with
    /// a slow attack while calm.
    func pad(bars: Int) {
        let length = stepSeconds * Float(MusicScore.steps * bars)
        let attack = 1.4 - 1.0 * tension
        let cutoff = Float(arrangement.cutoffHz.at(percent: Int(stress * 0.6)))
        for (index, offset) in chord.enumerated() {
            for side: Float in [-1, 1] {
                var pad = voice(
                    .saw, SynthDSP.frequency(score.root + 24 + offset), amplitude: 0.05, attack: attack,
                    decay: 1.5, sustain: 0.85, release: 1.6, gate: length)
                pad.second = 1 + 0.0035 * side * Float(1 + index % 2)
                pad.pan = 0.55 * side
                pad.space = 0.65
                pad.cutoff = cutoff * 0.55
                pad.cutoffTarget = cutoff
                pad.cutoffGlide = SynthDSP.decay(length * 0.4, rate: rate)
                pad.resonance = 0.9
                pad.ducks = true
                add(pad)
            }
        }
    }

    /// The arpeggio: 8ths while calm (with rests), 16ths once driving, a
    /// ratchet on some steps under high stress.
    private func arpeggio(step: Int, gain: Float, driving: Bool) {
        if !driving && (step % 2 == 1 || score.arpRests.contains(step)) { return }
        guard !score.arp.isEmpty else { return }
        let tone = score.arp[(bar * MusicScore.steps + step) % score.arp.count]
        let note = score.root + 36 + chord[tone % 4] + 12 * (tone / 4)
        let ratchet = driving && Int(stress) >= 55 && score.arpRatchets.contains(step)
        let hits = ratchet ? 2 : 1
        let length = stepSeconds * (driving ? 1 : 2) / Float(hits)
        for hit in 0..<hits {
            var arp = voice(
                .square, SynthDSP.frequency(note), amplitude: 0.11 * gain, decay: 0.1 + 0.08 * (1 - tension),
                gate: length)
            arp.second = 1.004
            arp.width = 0.5 - 0.2 * tension
            arp.cutoff = Float(arrangement.cutoffHz.at(percent: Int(stress))) * 0.6
            arp.cutoffTarget = arp.cutoff
            arp.sweep = 1.8
            arp.sweepDecay = SynthDSP.decay(0.05, rate: rate)
            arp.resonance = 2.2
            arp.pan = step % 4 < 2 ? -0.35 : 0.35
            arp.space = 0.6
            arp.ducks = true
            arp.delay = Int(Float(hit) * length * rate)
            add(arp)
        }
    }

    /// Soft ticks on the beat: the crack screen's slot clock.
    private func tick(step: Int, gain: Float) {
        var tick = voice(.sine, step == 0 ? 2600 : 1900, amplitude: 0.035 * gain, decay: 0.006, gate: 0.01)
        tick.pan = step.isMultiple(of: 8) ? -0.4 : 0.4
        tick.space = 0.3
        add(tick)
    }

    /// The bass: two long notes a bar while calm; once driving, the
    /// track's pattern in 16ths, accented, brighter and harder with stress.
    private func bass(step: Int, gain: Float, driving: Bool) {
        let root = score.root + 12 + (chord.first ?? 0)
        if !driving {
            guard step == 0 || step == 8 else { return }
            var bass = voice(
                .saw, SynthDSP.frequency(root), amplitude: 0.16 * gain, attack: 0.02, decay: 0.6, sustain: 0.5,
                release: 0.2, gate: stepSeconds * 7)
            bass.second = 0.5
            bass.cutoff = 260
            bass.cutoffTarget = 260
            bass.sweep = 1
            bass.sweepDecay = SynthDSP.decay(0.12, rate: rate)
            bass.resonance = 1.2
            bass.ducks = true
            add(bass)
            return
        }
        let plays: Bool =
            switch score.bass {
            case .rolling: true
            case .gallop: step % 4 != 1
            case .offbeat: step % 2 == 1 || step.isMultiple(of: 8)
            }
        guard plays else { return }
        let octave = step % 4 == 2 && score.bass != .offbeat ? 12 : 0
        let accent: Float = score.bassAccents.contains(step) ? 1.25 : 1
        var bass = voice(
            .saw, SynthDSP.frequency(root + octave), amplitude: 0.13 * gain * accent, decay: 0.18, sustain: 0.6,
            gate: stepSeconds * 0.7)
        bass.second = 0.5
        bass.cutoff = 140 + 280 * tension
        bass.cutoffTarget = bass.cutoff
        bass.sweep = (500 + 2100 * tension) * accent / bass.cutoff
        bass.sweepDecay = SynthDSP.decay(0.06, rate: rate)
        bass.resonance = 2 + 2.5 * tension
        bass.drive = 1.5 + 2.5 * tension
        bass.ducks = true
        add(bass)
    }

    /// Hats: sparse 8ths while calm, denser 16ths with stress, an open hat
    /// on the off-beat near the top.
    private func hats(step: Int, gain: Float, driving: Bool) {
        let density = arrangement.hatDensity.at(percent: Int(stress))
        guard step < score.hats.count, score.hats[step] < density, driving || step.isMultiple(of: 2) else { return }
        let open = step % 4 == 2 && Int(stress) >= 60
        var hat = voice(
            .noise, 1, amplitude: (step.isMultiple(of: 2) ? 0.05 : 0.035) * gain, decay: open ? 0.06 : 0.012,
            gate: 0.01)
        hat.filter = SynthFilter(kind: .highPass)
        hat.cutoff = 7500
        hat.cutoffTarget = 7500
        hat.resonance = 0.9
        hat.pan = 0.25
        hat.space = 0.15
        add(hat)
    }

    /// The beat: a soft heartbeat while calm, a half-time snare from the
    /// backbeat stress, four on the floor and metal only near the top.
    private func drums(step: Int, gain: Float) {
        let stressPercent = Int(stress)
        let floor = stressPercent >= arrangement.floorFrom
        let kicks: [Int] =
            floor
            ? (stressPercent >= 90 ? [0, 4, 8, 12, 14] : [0, 4, 8, 12])
            : (stressPercent >= 40 ? [0, 3, 8, 11] : [0, 3])
        if kicks.contains(step) {
            let soft = !floor && step % 8 == 3
            let level: Float = floor ? 0.4 : (soft ? 0.14 : 0.24)
            kick(amplitude: level * gain)
        }
        if stressPercent >= arrangement.backbeatFrom && (floor ? step % 8 == 4 : step == 8) {
            snare(gain: gain)
        }
        if stressPercent >= 50 && score.metal.contains(step) {
            var metal = voice(.ring, 523, amplitude: 0.07 * gain, decay: 0.03, gate: 0.01)
            metal.second = 2.5
            metal.filter = SynthFilter(kind: .bandPass)
            metal.cutoff = 2500
            metal.cutoffTarget = 2500
            metal.resonance = 2
            metal.pan = noise.next() * 0.7
            metal.space = 0.4
            add(metal)
        }
    }

    func kick(amplitude: Float) {
        var kick = voice(.sine, 180, amplitude: amplitude, decay: 0.28, gate: 0.005)
        kick.frequencyTarget = 46
        kick.frequencyGlide = SynthDSP.decay(0.03, rate: rate)
        kick.drive = 1.8
        add(kick)
        // The sidechain: everything held ducks under the kick, more when it
        // hits harder.
        duck(min(0.75, amplitude * 2.2))
    }

    private func snare(gain: Float) {
        var snare = voice(.noise, 1, amplitude: 0.3 * gain, decay: 0.09, gate: 0.005)
        snare.filter = SynthFilter(kind: .bandPass)
        snare.cutoff = 1900
        snare.cutoffTarget = 1900
        snare.resonance = 0.8
        snare.space = 0.45
        add(snare)
        var body = voice(.sine, 185, amplitude: 0.12 * gain, decay: 0.05, gate: 0.005)
        body.space = 0.3
        add(body)
    }

    /// The alarm's two-tone pulse.
    private func pulse() {
        let note = SynthDSP.frequency(score.root + 48)
        let half = stepSeconds * 3
        let ratios: [Float] = [1, pow(2, Float(1) / 12)]
        for (index, ratio) in ratios.enumerated() {
            var tone = voice(
                .square, note * ratio, amplitude: 0.03 * (0.6 + tension), attack: 0.01, decay: 0.2, sustain: 0.6,
                release: 0.08, gate: half)
            tone.cutoff = 1800
            tone.cutoffTarget = 1800
            tone.resonance = 1.5
            tone.space = 0.3
            tone.delay = Int(Float(index) * half * rate)
            add(tone)
        }
    }

    /// Glitches above the glitch stress: a modem chirp, a stutter or a
    /// crush, on a random 16th.
    private func glitches(step: Int) {
        let over = Int(stress) - arrangement.glitchFrom
        guard over > 0 else { return }
        let chance = Float(arrangement.glitchPercentAtMax * over / max(1, 100 - arrangement.glitchFrom)) / 100
        guard noise.unit() < chance else { return }
        switch Int(noise.unit() * 3) {
        case 0:
            var chirp = voice(.square, 1500, amplitude: 0.025, decay: 1, sustain: 1, release: 0.01, gate: stepSeconds)
            chirp.hop = Int(0.006 * rate)
            chirp.pan = noise.next()
            chirp.space = 0.5
            add(chirp)
        case 1: stutter()
        default: crush()
        }
    }
}
