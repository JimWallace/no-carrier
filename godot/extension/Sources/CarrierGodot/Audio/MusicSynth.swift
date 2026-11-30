import CarrierCore
import CarrierMusic
import Foundation

/// The soundtrack's synth: it plays a `MusicScore` in real time, follows a
/// `MusicMood` and plays `MusicCue`s on the next 16th. Its layers are a
/// drone and a pad (always), an arpeggio and soft ticks (depth 1), a bass
/// pulse and hats (depth 2), a heartbeat kick (depth 3), and, as the stress
/// rises, a faster tempo, brighter filters, a backbeat, glitches, the
/// alarm's pulse and, near the top, four on the floor. Frontend only: it
/// reads the game's state through the mood and never touches the game.
final class MusicSynth {
    let rate: Float
    private(set) var score: MusicScore
    private(set) var arrangement: MusicArrangement
    private(set) var tempo: MusicTempo
    /// How the style's voices sound, in percent of the defaults here.
    private(set) var patch: MusicPatch
    /// The style's drum pattern.
    private(set) var beat: MusicBeat
    /// The style's riff, if it has one.
    private(set) var riffShape: MusicRiff?
    /// The style's lead theme, if it has one.
    private(set) var leadShape: MusicLead?
    /// The style to switch to on the next downbeat.
    private var pending: (score: MusicScore, style: MusicStyle)?
    /// The tempo of the bar being played.
    private(set) var bpm: Double

    var target = MusicMood(stress: 0, depth: 0)
    /// The stress the music has caught up to, 0 to 100.
    private(set) var stress: Float = 0
    /// How loud each depth's layers are now, 0 to 1 (index = depth).
    private var layers: [Float] = [1, 0, 0, 0]
    private var imminent: Float = 0
    var voices: [SynthVoice] = []
    private var pendingCues: [MusicCue] = []
    private(set) var step = 0
    private(set) var bar = 0
    private var untilStep: Double = 0
    private(set) var chord: [Int]
    var noise: SynthNoise
    private var nextSeed: UInt32 = 1
    private var drone: DroneBed
    private var riser = RiserBed()
    private var glitch = GlitchEffect()
    /// The sample clock.
    private(set) var clock = 0
    /// The arrangement rests until this sample (after a resolve or a hang-up).
    var restUntil = 0
    /// A trace in progress: samples since the tape began to stop.
    var collapse: Int?
    /// The beds (drone, riser) are silent until this sample, then come back.
    var bedsSilentUntil = 0
    private var bedLevel: Float = 1
    private var scene: MusicScene = .playing
    private(set) var phrasing: MusicPhrasing
    /// Where this bar falls in its phrase, for the beat.
    private(set) var section: MusicSection = .groove
    /// The sidechain pump: how far the ducking voices are pulled down now
    /// (0 to 1), and where that is heading. A kick sets the target and it
    /// recovers over about a beat.
    private var pump: Float = 0
    private var pumpTarget: Float = 0
    /// How far the drone steps back while the drums play (0 to 1): the bass
    /// carries the low end then, and the drone swells back in a breakdown.
    private var droneBack: Float = 0

    init(score: MusicScore, style: MusicStyle, rate: Float) {
        self.rate = rate
        self.score = score
        arrangement = style.arrangement
        phrasing = style.phrasing
        tempo = style.tempo
        patch = style.patch
        beat = style.beat ?? .standard
        riffShape = style.riff
        leadShape = style.lead
        bpm = Double(score.bpm)
        chord = score.chords.first ?? [0, 3, 7, 10]
        noise = SynthNoise(seed: UInt32(truncatingIfNeeded: score.root &* 2_654_435_761 &+ score.bpm))
        drone = DroneBed(root: SynthDSP.frequency(score.root), rate: rate)
    }

    /// The seconds in one 16th at the current tempo.
    var stepSeconds: Float { Float(15 / bpm) }

    func follow(_ mood: MusicMood) {
        if mood.scene == .playing && [.won, .lost, .gone].contains(scene) {
            // A new breach after an ending: the music comes back at once.
            restUntil = clock
            bedsSilentUntil = min(bedsSilentUntil, clock)
        }
        scene = mood.scene
        switch mood.scene {
        case .playing: target = mood
        case .between: target = MusicMood(stress: mood.stress / 2, depth: min(mood.depth, 1))
        case .won, .lost, .gone: target = MusicMood(stress: 0, depth: 0)
        }
    }

    /// Plays `score` in `style` from the next downbeat: the old notes ring
    /// out under the new style's first chord, and its phrase starts afresh.
    func switchTo(score: MusicScore, style: MusicStyle) {
        pending = (score, style)
    }

    func cue(_ cue: MusicCue) {
        pendingCues.append(cue)
    }

    /// The next `frames` samples of both buses.
    func render(frames: Int) -> SynthMix {
        var mix = SynthMix(count: frames)
        var done = 0
        while done < frames {
            if untilStep <= 0 {
                tick()
                untilStep += Double(rate) * 15 / bpm
            }
            let count = min(frames - done, max(1, Int(untilStep.rounded(.up))))
            renderSegment(into: &mix, from: done, count: count)
            done += count
            untilStep -= Double(count)
        }
        return mix
    }

    /// A seed for a new voice's noise and phases.
    func seed() -> UInt32 {
        nextSeed = nextSeed &* 1_664_525 &+ 1_013_904_223
        return nextSeed
    }

    /// The gain of a layer that needs `depth`.
    func layer(_ depth: Int) -> Float { layers[min(max(depth, 0), 3)] }

    private func renderSegment(into mix: inout SynthMix, from start: Int, count: Int) {
        smooth(seconds: Float(count) / rate)
        var pitch: Float = 1
        if let since = collapse {
            let stop = 1.3 * rate
            pitch = max(0, 1 - Float(since) / stop)
            pitch *= pitch
            collapse = since + count
            if Float(since + count) >= stop {
                collapse = nil
                finishCollapse()
                pitch = 1
            }
        }
        let bedTarget: Float = clock < bedsSilentUntil ? 0 : 1
        // The voices that duck under the kick render apart, then pump.
        var ducked = SynthMix(count: count)
        let drums = section == .groove || section == .drop ? layer(arrangement.beatDepth) : 0
        droneBack += (drums * 0.55 - droneBack) * min(1, Float(count) / rate / 1.5)
        drone.render(
            into: &ducked, range: 0..<count,
            level: bedLevel * bedLevel * (1 - droneBack) * Self.share(patch.kit.drone), stress: stress / 100,
            rub: imminent, pitch: pitch)
        riser.render(into: &mix, from: start, count: count, level: imminent * bedLevel, rate: rate)
        // The beds drop at once and come back slowly, over four seconds.
        let seconds = Float(count) / rate
        bedLevel =
            bedTarget < bedLevel ? max(bedTarget, bedLevel - seconds * 20) : min(bedTarget, bedLevel + seconds / 4)
        var index = 0
        while index < voices.count {
            if voices[index].ducks {
                voices[index].render(into: &ducked, from: 0, count: count, pitch: pitch, rate: rate)
            } else {
                voices[index].render(into: &mix, from: start, count: count, pitch: pitch, rate: rate)
            }
            if voices[index].finished {
                voices.swapAt(index, voices.count - 1)
                voices.removeLast()
            } else {
                index += 1
            }
        }
        applyPump(ducked, into: &mix, from: start)
        glitch.apply(to: &mix, from: start, count: count)
        clock += count
    }

    /// Adds the ducking voices into `mix`, pulled down by the pump: down in
    /// a few milliseconds on the kick, back up over most of a beat.
    private func applyPump(_ ducked: SynthMix, into mix: inout SynthMix, from start: Int) {
        let attack = 1 - SynthDSP.decay(0.004, rate: rate)
        let recover = SynthDSP.decay(stepSeconds * 1.1, rate: rate)
        for index in 0..<ducked.count {
            pump += (pumpTarget - pump) * attack
            pumpTarget *= recover
            let gain = 1 - pump
            mix.dryLeft[start + index] += ducked.dryLeft[index] * gain
            mix.dryRight[start + index] += ducked.dryRight[index] * gain
            mix.spaceLeft[start + index] += ducked.spaceLeft[index] * gain
            mix.spaceRight[start + index] += ducked.spaceRight[index] * gain
        }
    }

    /// Ducks the pumping voices by `depth` (0 to 1): the kick's sidechain,
    /// as deep as the patch's pump.
    func duck(_ depth: Float) {
        pumpTarget = max(pumpTarget, min(depth * Self.share(patch.kit.pump), 0.95))
    }

    /// A patch percent as a factor: 100 is 1.
    static func share(_ percent: Int) -> Float { Float(percent) / 100 }

    /// The synth's wave for a patch's.
    static func wave(_ wave: MusicWave) -> SynthVoice.Wave {
        switch wave {
        case .saw: .saw
        case .square: .square
        case .triangle: .triangle
        case .sine: .sine
        }
    }

    /// The mood the music plays drifts toward the target: the stress over
    /// a couple of seconds, each layer in or out over about two bars.
    private func smooth(seconds: Float) {
        let toward = min(1, seconds / 1.8)
        stress += (Float(target.stress) - stress) * toward
        let wanted: Float = target.imminent ? 1 : 0
        imminent += (wanted - imminent) * min(1, seconds / (wanted > imminent ? 2.5 : 0.25))
        for depth in 1...3 {
            let goal: Float = target.depth >= depth ? 1 : 0
            let rate = seconds / (goal > layers[depth] ? 3 : 2)
            layers[depth] += max(-rate, min(rate, goal - layers[depth]))
        }
    }

    /// One 16th: the next cue that waits (one a 16th, so an action's
    /// events land in order, as the screen plays them out), then each
    /// layer's notes.
    private func tick() {
        if !pendingCues.isEmpty { play(pendingCues.removeFirst()) }
        if step == 0 { startBar() }
        glitch.step(length: Int(Double(rate) * 15 / bpm))
        if collapse == nil && clock >= restUntil {
            sequence(step: step)
        }
        step = (step + 1) % MusicScore.steps
        if step == 0 { bar += 1 }
    }

    /// A new bar: the tempo follows the stress, and the chord moves on
    /// every bar under stress, every two bars when calm.
    private func startBar() {
        if let next = pending {
            pending = nil
            if next.score.root != score.root { drone = DroneBed(root: SynthDSP.frequency(next.score.root), rate: rate) }
            score = next.score
            arrangement = next.style.arrangement
            phrasing = next.style.phrasing
            tempo = next.style.tempo
            patch = next.style.patch
            beat = next.style.beat ?? .standard
            riffShape = next.style.riff
            leadShape = next.style.lead
            bar = 0
        }
        let stressPercent = Int(stress)
        bpm = Double(score.bpm) * Double(100 + stressPercent * tempo.stressBoostPercent / 100) / 100
        section = phrasing.section(bar: bar, stress: stressPercent)
        let every = stressPercent >= arrangement.chordEveryBarFrom ? 1 : 2
        guard bar.isMultiple(of: every) else { return }
        let loop = stressPercent >= arrangement.tenseFrom ? score.tenseChords : score.chords
        guard !loop.isEmpty else { return }
        chord = loop[(bar / every) % loop.count]
        if collapse == nil && clock >= restUntil {
            pad(bars: every)
        }
    }

    /// A voice with an envelope; times in seconds.
    func voice(
        _ wave: SynthVoice.Wave, _ frequency: Float, amplitude: Float, attack: Float = 0.002, decay: Float,
        sustain: Float = 0, release: Float = 0.05, gate: Float
    ) -> SynthVoice {
        SynthVoice(
            wave: wave, frequency: frequency, amplitude: amplitude,
            envelope: SynthEnvelope(
                attack: attack, decay: decay, sustain: sustain, release: release, gate: gate, rate: rate),
            seed: seed())
    }

    func add(_ voice: SynthVoice) {
        // The band (two guitar takes, a bass and its sub, a four-part snare)
        // holds about 60 voices at once and more in a fill; the cap stays
        // above that so it never cuts a ringing chord off.
        if voices.count >= 160 { voices.removeFirst() }
        voices.append(voice)
    }

    /// Fades every sounding voice over `seconds`.
    func fadeAll(_ seconds: Float) {
        let factor = SynthDSP.decay(seconds, rate: rate)
        for index in voices.indices { voices[index].fade = factor }
    }

    func stutter() { glitch.stutterNext = true }

    func crush() { glitch.crushNext = true }
}
