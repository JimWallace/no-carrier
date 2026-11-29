/// Xorshift: white noise for the drums and the glitches. It is the synth's
/// own, seeded per voice; the game's PRNG is never touched.
struct SynthNoise {
    private var state: UInt32

    init(seed: UInt32) { state = seed == 0 ? 0x9E37_79B9 : seed }

    /// A sample in -1...1.
    @inline(__always) mutating func next() -> Float {
        state ^= state << 13
        state ^= state >> 17
        state ^= state << 5
        return Float(Int32(bitPattern: state)) / Float(Int32.max)
    }

    /// A value in 0..<1.
    mutating func unit() -> Float { (next() + 1) / 2 }
}
