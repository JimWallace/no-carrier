import Foundation

/// The small pieces of the soundtrack's synth: a filter, an envelope, the
/// oscillators and a noise source. Floating point is fine here: this is the
/// frontend, and no rule reads a sample.
enum SynthDSP {
    /// The frequency of a MIDI note.
    static func frequency(_ note: Int) -> Float {
        440 * pow(2, Float(note - 69) / 12)
    }

    /// A per-sample factor that falls by 1/e every `seconds`.
    static func decay(_ seconds: Float, rate: Float) -> Float {
        seconds <= 0 ? 0 : exp(-1 / (seconds * rate))
    }

    /// PolyBLEP: rounds off the step in a naive saw or square, so a high
    /// note does not alias into a hiss.
    @inline(__always) static func blep(_ phase: Float, _ step: Float) -> Float {
        if phase < step {
            let x = phase / step
            return x + x - x * x - 1
        }
        if phase > 1 - step {
            let x = (phase - 1) / step
            return x * x + x + x + 1
        }
        return 0
    }
}
