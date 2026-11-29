/// Attack, decay to a sustain, and release once the gate closes.
struct SynthEnvelope {
    private let attack: Int
    private let decay: Float
    private let sustain: Float
    private let release: Float
    private let gate: Int
    private var level: Float = 0
    private var time = 0

    /// Times in seconds; `gate` is when the release starts.
    init(attack: Float, decay: Float, sustain: Float, release: Float, gate: Float, rate: Float) {
        self.attack = max(1, Int(attack * rate))
        self.decay = SynthDSP.decay(decay, rate: rate)
        self.sustain = sustain
        self.release = SynthDSP.decay(release, rate: rate)
        self.gate = max(1, Int(gate * rate))
    }

    var finished: Bool { time > gate && level < 0.0001 }

    @inline(__always) mutating func next() -> Float {
        if time < gate {
            if time < attack {
                level += (1 - level) / Float(attack - time)
            } else {
                level = sustain + (level - sustain) * decay
            }
        } else {
            level *= release
        }
        time += 1
        return level
    }
}
