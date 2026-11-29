/// The digital glitches laid over one 16th of the mix: a stutter (its
/// first 32nd, four times) or a crush (a coarse sample-and-hold).
struct GlitchEffect {
    private enum Mode { case none, stutter, crush }

    var stutterNext = false
    var crushNext = false
    private var mode = Mode.none
    private var remaining = 0
    private var slice = 0
    private var position = 0
    private var saved: [[Float]] = [[], [], [], []]
    private var held: [Float] = [0, 0, 0, 0]

    /// A new 16th of `length` samples begins.
    mutating func step(length: Int) {
        mode = stutterNext ? .stutter : crushNext ? .crush : .none
        stutterNext = false
        crushNext = false
        remaining = length
        slice = max(1, length / 4)
        position = 0
        for channel in 0..<4 { saved[channel].removeAll(keepingCapacity: true) }
    }

    mutating func apply(to mix: inout SynthMix, from start: Int, count: Int) {
        guard mode != .none else { return }
        for index in start..<(start + count) where remaining > 0 {
            for channel in 0..<4 {
                let value = Self.read(mix, channel, index)
                switch mode {
                case .stutter:
                    if position < slice {
                        saved[channel].append(value)
                    } else {
                        Self.write(&mix, channel, index, saved[channel][position % slice] * 0.9)
                    }
                case .crush:
                    if position.isMultiple(of: 6) { held[channel] = (value * 12).rounded() / 12 }
                    Self.write(&mix, channel, index, held[channel])
                case .none: break
                }
            }
            position += 1
            remaining -= 1
        }
    }

    private static func read(_ mix: SynthMix, _ channel: Int, _ index: Int) -> Float {
        switch channel {
        case 0: mix.dryLeft[index]
        case 1: mix.dryRight[index]
        case 2: mix.spaceLeft[index]
        default: mix.spaceRight[index]
        }
    }

    private static func write(_ mix: inout SynthMix, _ channel: Int, _ index: Int, _ value: Float) {
        switch channel {
        case 0: mix.dryLeft[index] = value
        case 1: mix.dryRight[index] = value
        case 2: mix.spaceLeft[index] = value
        default: mix.spaceRight[index] = value
        }
    }
}
