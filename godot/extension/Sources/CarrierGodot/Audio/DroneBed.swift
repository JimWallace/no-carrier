import Foundation

/// The drone under everything: the root and its fifth on detuned saws and a
/// sub, through a filter that breathes slowly and opens with the stress.
/// While a blow is coming, a minor second rubs against the root.
struct DroneBed {
    private let root: Float
    private let rate: Float
    private var phases: [Float] = [0, 0.13, 0.4, 0.7, 0.21, 0.55]
    private var left = SynthFilter()
    private var right = SynthFilter()
    private var lfo: Float = 0
    private var subPhase: Float = 0
    private var age = 0

    init(root: Float, rate: Float) {
        self.root = root
        self.rate = rate
    }

    /// `stress` and `rub` are 0 to 1.
    mutating func render(
        into mix: inout SynthMix, range: Range<Int>, level: Float, stress: Float, rub: Float, pitch: Float
    ) {
        guard level > 0.0005 else {
            age += range.count
            return
        }
        // Left: root, fifth, rub. Right: the same, detuned the other way.
        let ratios: [Float] = [0.9996, 1.4994, 1.0595 * 2, 1.0004, 1.5006, 1.0595 * 2.002]
        let weights: [Float] = [1, 0.6, 0.45 * rub, 1, 0.6, 0.45 * rub]
        let gain = 0.11 * level
        for index in range {
            if age.isMultiple(of: 32) {
                lfo = 0.5 + 0.5 * sin(2 * Float.pi * Float(age) / (rate * 11))
                let cutoff = 180 + 380 * lfo + 900 * stress + 600 * rub
                left.tune(cutoff: cutoff, resonance: 1.6, rate: rate)
                right.tune(cutoff: cutoff, resonance: 1.6, rate: rate)
            }
            var sums: (Float, Float) = (0, 0)
            for osc in 0..<6 {
                let step = root * ratios[osc] * pitch / rate
                let phase = phases[osc]
                let value = (2 * phase - 1 - SynthDSP.blep(phase, step)) * weights[osc]
                if osc < 3 { sums.0 += value } else { sums.1 += value }
                phases[osc] = phase + step >= 1 ? phase + step - 1 : phase + step
            }
            let sub = sin(2 * Float.pi * subPhase) * 0.5
            subPhase += root * 0.5 * pitch / rate
            if subPhase >= 1 { subPhase -= 1 }
            mix.dryLeft[index] += left.process(sums.0 + sub) * gain
            mix.dryRight[index] += right.process(sums.1 + sub) * gain
            age += 1
        }
    }
}
