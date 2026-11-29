import CarrierCore
import CarrierMusic
import Foundation

/// The arrangement: which layers play on each 16th, and how. The numbers
/// here are the sound (envelopes, levels, filters); where each part comes
/// in, how the stress moves it, and each style's patch (a percent of each
/// number here) are `music.json`.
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
        if let shape = leadShape, let bars = score.leadNotes, !bars.isEmpty, stressPercent >= shape.from,
            layer(shape.depth) > 0.01, bar % 4 < 2
        {
            lead(step: step, gain: layer(shape.depth), shape: shape, bar: bars[(bar % 4) % bars.count])
        }
        if let shape = riffShape, stressPercent >= shape.from, layer(shape.depth) > 0.01 {
            if let bars = score.riffNotes, !bars.isEmpty {
                writtenRiff(step: step, gain: layer(shape.depth), shape: shape, resting: resting, bars: bars)
            } else {
                riff(step: step, gain: layer(shape.depth), shape: shape, resting: resting)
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
        swell(gain: gain * Self.share(patch.kit.swell))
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
        let tone = patch.pad
        let length = stepSeconds * Float(MusicScore.steps * bars)
        let attack = (1.4 - 1.0 * tension) * Self.share(tone.attack)
        let cutoff = Float(arrangement.cutoffHz.at(percent: Int(stress * 0.6))) * Self.share(tone.bright)
        for (index, offset) in chord.enumerated() {
            for side: Float in [-1, 1] {
                var pad = voice(
                    Self.wave(tone.wave), SynthDSP.frequency(score.root + 24 + 12 * tone.octave + offset),
                    amplitude: 0.05 * Self.share(tone.level), attack: attack, decay: 1.5 * Self.share(tone.decay),
                    sustain: 0.85, release: 1.6, gate: length)
                pad.second = 1 + 0.0035 * side * Float(1 + index % 2)
                pad.pan = 0.55 * side
                pad.space = min(1, 0.65 * Self.share(tone.space))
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
        let sound = patch.arp
        let note = score.root + 36 + 12 * sound.octave + chord[tone % 4] + 12 * (tone / 4)
        let ratchet = driving && Int(stress) >= 55 && score.arpRatchets.contains(step)
        let hits = ratchet ? 2 : 1
        let length = stepSeconds * (driving ? 1 : 2) / Float(hits)
        for hit in 0..<hits {
            var arp = voice(
                Self.wave(sound.wave), SynthDSP.frequency(note), amplitude: 0.11 * gain * Self.share(sound.level),
                attack: 0.002 * Self.share(sound.attack), decay: (0.1 + 0.08 * (1 - tension)) * Self.share(sound.decay),
                gate: length)
            arp.second = 1.004
            arp.width = 0.5 - 0.2 * tension
            arp.cutoff = Float(arrangement.cutoffHz.at(percent: Int(stress))) * 0.6 * Self.share(sound.bright)
            arp.cutoffTarget = arp.cutoff
            arp.sweep = 1.8
            arp.sweepDecay = SynthDSP.decay(0.05, rate: rate)
            arp.resonance = 2.2
            arp.pan = step % 4 < 2 ? -0.35 : 0.35
            arp.space = min(1, 0.6 * Self.share(sound.space))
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
        if let bars = score.bassNotes ?? (riffShape?.bassDoubles == true ? score.riffNotes : nil), !bars.isEmpty {
            writtenBass(step: step, gain: gain, bars: bars)
            return
        }
        let sound = patch.bass
        let wave = Self.wave(sound.wave)
        let level = Self.share(sound.level)
        let bright = Self.share(sound.bright)
        let root = score.root + 12 + 12 * sound.octave + (chord.first ?? 0)
        if !driving {
            guard step == 0 || step == 8 else { return }
            var bass = voice(
                wave, SynthDSP.frequency(root), amplitude: 0.16 * gain * level, attack: 0.02 * Self.share(sound.attack),
                decay: 0.6 * Self.share(sound.decay), sustain: 0.5, release: 0.2, gate: stepSeconds * 7)
            bass.second = 0.5
            bass.cutoff = 260 * bright
            bass.cutoffTarget = bass.cutoff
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
            wave, SynthDSP.frequency(root + octave), amplitude: 0.13 * gain * accent * level,
            decay: 0.18 * Self.share(sound.decay), sustain: 0.6, gate: stepSeconds * 0.7)
        bass.second = 0.5
        bass.cutoff = (140 + 280 * tension) * bright
        bass.cutoffTarget = bass.cutoff
        bass.sweep = (500 + 2100 * tension) * accent * bright / bass.cutoff
        bass.sweepDecay = SynthDSP.decay(0.06, rate: rate)
        bass.resonance = 2 + 2.5 * tension
        bass.drive = (1.5 + 2.5 * tension) * Self.share(sound.drive)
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
            .noise, 1, amplitude: (step.isMultiple(of: 2) ? 0.05 : 0.035) * gain * Self.share(patch.kit.hats),
            decay: open ? 0.06 : 0.012,
            gate: 0.01)
        hat.filter = SynthFilter(kind: .highPass)
        hat.cutoff = 7500
        hat.cutoffTarget = 7500
        hat.resonance = 0.9
        hat.pan = 0.25
        hat.space = 0.15
        add(hat)
    }

    /// The beat: the style's pattern for the kick and the snare, and metal
    /// only near the top.
    private func drums(step: Int, gain: Float) {
        if beat == .rock {
            rockDrums(step: step, gain: gain)
            return
        }
        let stressPercent = Int(stress)
        let floor = stressPercent >= arrangement.floorFrom
        if let level = kickLevel(step: step, stress: stressPercent, floor: floor) {
            kick(amplitude: level * gain * Self.share(patch.kit.kick))
        }
        let backbeat: Bool =
            switch beat {
            case .standard: floor ? step % 8 == 4 : step == 8
            case .halftime: step == 8
            case .double, .rock: step % 8 == 4
            }
        if stressPercent >= arrangement.backbeatFrom && backbeat {
            snare(gain: gain * Self.share(patch.kit.snare))
        }
        if stressPercent >= 50 && patch.kit.metal > 0 && score.metal.contains(step) {
            metalHit(gain: gain)
        }
    }

    /// A metallic clang, panned at random.
    func metalHit(gain: Float) {
        var metal = voice(.ring, 523, amplitude: 0.07 * gain * Self.share(patch.kit.metal), decay: 0.03, gate: 0.01)
        metal.second = 2.5
        metal.filter = SynthFilter(kind: .bandPass)
        metal.cutoff = 2500
        metal.cutoffTarget = 2500
        metal.resonance = 2
        metal.pan = noise.next() * 0.7
        metal.space = 0.4
        add(metal)
    }

    /// The kick's level on `step`, or nil for none. Standard: a soft
    /// heartbeat while calm, four on the floor from the floor stress.
    /// Half-time: a heavy kick around the snare on beat 3. Double: four on
    /// the floor while calm, every 16th from the floor stress, the beats
    /// accented.
    private func kickLevel(step: Int, stress: Int, floor: Bool) -> Float? {
        switch beat {
        case .standard:
            let kicks: [Int] =
                floor
                ? (stress >= 90 ? [0, 4, 8, 12, 14] : [0, 4, 8, 12])
                : (stress >= 40 ? [0, 3, 8, 11] : [0, 3])
            guard kicks.contains(step) else { return nil }
            return floor ? 0.4 : (step % 8 == 3 ? 0.14 : 0.24)
        case .halftime:
            let kicks: [Int] = floor ? [0, 3, 6, 10, 11, 14] : (stress >= 40 ? [0, 6, 10] : [0, 10])
            guard kicks.contains(step) else { return nil }
            return step == 0 || step == 10 ? 0.44 : 0.3
        case .double:
            guard floor || step.isMultiple(of: 4) else { return nil }
            return step.isMultiple(of: 4) ? 0.4 : 0.22
        case .rock:
            // The rock kit plays its own voices (`rockDrums`).
            return nil
        }
    }

    /// The riff: power chords on saws driven hard, two takes panned apart.
    /// A muted chug is short and dark; an open hit rings and opens up. In a
    /// breakdown only the downbeat plays, left to ring through the bar.
    private func riff(step: Int, gain: Float, shape: MusicRiff, resting: Bool) {
        guard let chugs = score.riff, chugs.contains(step), !resting || step == 0 else { return }
        let sound = shape.voice
        let open = resting || (score.riffOpen ?? []).contains(step)
        let root = score.root + 12 + 12 * sound.octave + (chord.first ?? 0)
        let length = open ? stepSeconds * (resting ? 14 : 3) : stepSeconds * 0.55
        for (index, interval) in (open ? [0, 7, 12] : [0, 7]).enumerated() {
            for side: Float in [-1, 1] {
                var take = voice(
                    Self.wave(sound.wave), SynthDSP.frequency(root + interval),
                    amplitude: (open ? 0.05 : 0.065) * gain * Self.share(sound.level),
                    attack: 0.002 * Self.share(sound.attack),
                    decay: (open ? 0.9 : 0.09) * Self.share(sound.decay), sustain: open ? 0.55 : 0.1,
                    release: open ? 0.25 : 0.03, gate: length)
                take.second = 1 + 0.006 * side + 0.002 * Float(index)
                take.pan = 0.6 * side
                take.space = min(1, 0.22 * Self.share(sound.space))
                take.cutoff = (open ? 2600 : 1100) * Self.share(sound.bright) * (0.8 + 0.4 * tension)
                take.cutoffTarget = take.cutoff
                take.sweep = open ? 0 : 0.8
                take.sweepDecay = SynthDSP.decay(0.03, rate: rate)
                take.resonance = 1.1
                take.drive = 5 * Self.share(sound.drive)
                add(take)
            }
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
