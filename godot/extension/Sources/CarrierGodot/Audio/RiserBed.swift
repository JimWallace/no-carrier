import Foundation

/// The blow to come: a Shepard tone that rises without end (the turn ends
/// when the player says so, so no riser of a fixed length could meet it),
/// with a breath of band-passed noise.
struct RiserBed {
    private var position: Float = 0
    private var phases: [Float] = Array(repeating: 0, count: 6)
    private var filter = SynthFilter(kind: .bandPass)
    private var noise = SynthNoise(seed: 0x5EED)
    private var age = 0

    mutating func render(into mix: inout SynthMix, from start: Int, count: Int, level: Float, rate: Float) {
        guard level > 0.001 else {
            age += count
            return
        }
        let gain = pow(level, 1.5) * 0.035
        let climb = 0.3 / rate
        for index in start..<(start + count) {
            if age.isMultiple(of: 64) {
                filter.tune(cutoff: 300 + 1800 * position / 6, resonance: 3, rate: rate)
            }
            var value: Float = 0
            for partial in 0..<6 {
                let place = (Float(partial) + position).truncatingRemainder(dividingBy: 6)
                let frequency = 55 * pow(2, place)
                let weight = exp(-0.5 * ((place - 3) / 1.1) * ((place - 3) / 1.1))
                phases[partial] += frequency / rate
                if phases[partial] >= 1 { phases[partial] -= 1 }
                value += weight * sin(2 * Float.pi * phases[partial])
            }
            value += 0.2 * filter.process(noise.next())
            position += climb
            if position >= 6 { position -= 6 }
            mix.dryLeft[index] += value * gain
            mix.dryRight[index] += value * gain
            age += 1
        }
    }
}
