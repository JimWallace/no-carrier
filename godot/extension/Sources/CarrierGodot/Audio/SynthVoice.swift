import Foundation

/// One sounding note: up to two oscillators, a filter with its own sweep,
/// an envelope, a place in the stereo field and a share sent to the space
/// bus. Drums, chords, the arpeggio and the stingers are all voices.
struct SynthVoice {
    enum Wave {
        case saw, square, sine, noise
        /// Soft and hollow, with no edge to alias.
        case triangle
        /// Two squares multiplied: a metallic clang.
        case ring
    }

    var wave: Wave
    var frequency: Float
    /// The frequency glides toward this (a kick's drop, the sysop's fall).
    var frequencyTarget: Float
    /// Per-sample glide toward the target: 0 jumps, near 1 is slow.
    var frequencyGlide: Float = 0
    /// A second oscillator at this ratio (a detune, a fifth); 0 for none.
    var second: Float = 0
    /// The square's width, 0 to 1.
    var width: Float = 0.5
    var amplitude: Float
    /// -1 (left) to 1 (right).
    var pan: Float = 0
    /// The share sent to the space bus, 0 to 1.
    var space: Float = 0
    /// Ducks under the kick (the sidechain pump): pads, bass, arpeggio.
    var ducks = false
    var envelope: SynthEnvelope
    var filter = SynthFilter()
    var cutoff: Float = 18000
    var cutoffTarget: Float = 18000
    var cutoffGlide: Float = 0
    var resonance: Float = 0.7
    /// The filter's own sweep: the cutoff rises by this many times its
    /// value at the strike, and falls back with `sweepDecay`.
    var sweep: Float = 0
    var sweepDecay: Float = 0
    /// Soft saturation before the envelope; 0 for none.
    var drive: Float = 0
    /// Distort the oscillators, then filter: an amplifier into a speaker
    /// cabinet, where the default filters, then distorts.
    var driveFirst = false
    /// Offsets the signal into the saturation, so it clips one side harder
    /// (an amplifier's asymmetry, and its even harmonics).
    var bias: Float = 0
    /// A modem chirp: a new random frequency every this many samples.
    var hop = 0
    var noise: SynthNoise
    /// Samples to wait before it sounds.
    var delay = 0
    /// A fade-out laid over the envelope (a resolve or a hang-up clearing
    /// the arrangement): the per-sample factor, 1 for none.
    var fade: Float = 1
    private var fadeLevel: Float = 1
    private var phase: Float = 0
    private var phase2: Float = 0
    private var sweepLevel: Float = 1
    private var age = 0

    init(
        wave: Wave, frequency: Float, amplitude: Float, envelope: SynthEnvelope, seed: UInt32
    ) {
        self.wave = wave
        self.frequency = frequency
        frequencyTarget = frequency
        self.amplitude = amplitude
        self.envelope = envelope
        noise = SynthNoise(seed: seed)
        phase = noise.unit()
        phase2 = noise.unit()
    }

    var finished: Bool { delay <= 0 && (envelope.finished || fadeLevel < 0.0001) }

    /// Adds `count` samples from `start` into `mix`. `pitch` scales every
    /// frequency (the tape-stop of a trace).
    mutating func render(into mix: inout SynthMix, from start: Int, count: Int, pitch: Float, rate: Float) {
        let angle = (pan + 1) * Float.pi / 4
        let left = cos(angle) * amplitude
        let right = sin(angle) * amplitude
        var index = start
        let end = start + count
        while index < end && delay > 0 {
            delay -= 1
            index += 1
        }
        while index < end {
            if age.isMultiple(of: 16) {
                let swept = cutoff * (1 + sweep * sweepLevel)
                filter.tune(cutoff: swept, resonance: resonance, rate: rate)
            }
            if hop > 0 && age.isMultiple(of: hop) {
                frequency = 700 + noise.unit() * 3300
                frequencyTarget = frequency
            }
            let shaped: Float
            if driveFirst {
                let raw = oscillate(pitch: pitch, rate: rate)
                shaped = filter.process(tanh(raw * drive + bias) - tanh(bias))
            } else {
                let sample = filter.process(oscillate(pitch: pitch, rate: rate))
                shaped = drive > 0 ? tanh(sample * drive) : sample
            }
            fadeLevel *= fade
            let value = shaped * envelope.next() * fadeLevel
            mix.dryLeft[index] += value * left * (1 - space)
            mix.dryRight[index] += value * right * (1 - space)
            mix.spaceLeft[index] += value * left * space
            mix.spaceRight[index] += value * right * space
            frequency = frequencyTarget + (frequency - frequencyTarget) * frequencyGlide
            cutoff = cutoffTarget + (cutoff - cutoffTarget) * cutoffGlide
            sweepLevel *= sweepDecay
            age += 1
            index += 1
        }
    }

    @inline(__always) private mutating func oscillate(pitch: Float, rate: Float) -> Float {
        let step = min(frequency * pitch / rate, 0.45)
        var value = Self.wave(wave, phase: phase, step: step, width: width, noise: &noise)
        phase += step
        if phase >= 1 { phase -= 1 }
        if second > 0 {
            let step2 = min(step * second, 0.45)
            if wave == .ring {
                value *= Self.wave(.square, phase: phase2, step: step2, width: 0.5, noise: &noise)
            } else {
                value = 0.6 * (value + Self.wave(wave, phase: phase2, step: step2, width: width, noise: &noise))
            }
            phase2 += step2
            if phase2 >= 1 { phase2 -= 1 }
        }
        return value
    }

    @inline(__always) private static func wave(
        _ wave: Wave, phase: Float, step: Float, width: Float, noise: inout SynthNoise
    ) -> Float {
        switch wave {
        case .saw:
            return 2 * phase - 1 - SynthDSP.blep(phase, step)
        case .square, .ring:
            var shifted = phase + 1 - width
            if shifted >= 1 { shifted -= 1 }
            return (phase < width ? 1 : -1) + SynthDSP.blep(phase, step) - SynthDSP.blep(shifted, step)
        case .sine:
            return sin(2 * Float.pi * phase)
        case .triangle:
            return 4 * abs(phase - 0.5) - 1
        case .noise:
            return noise.next()
        }
    }
}
