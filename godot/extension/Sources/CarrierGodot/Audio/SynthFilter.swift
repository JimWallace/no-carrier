import Foundation

/// A state-variable filter in the topology-preserving form (Zavalishin,
/// Simper): stable while its cutoff moves, which a sweep needs.
struct SynthFilter {
    enum Kind { case lowPass, bandPass, highPass }

    var kind: Kind = .lowPass
    private var ic1: Float = 0
    private var ic2: Float = 0
    private var a1: Float = 1
    private var a2: Float = 0
    private var a3: Float = 0
    private var k: Float = 1

    init(kind: Kind = .lowPass) { self.kind = kind }

    mutating func tune(cutoff: Float, resonance: Float, rate: Float) {
        let limited = min(max(cutoff, 20), rate * 0.45)
        let g = tan(Float.pi * limited / rate)
        k = 1 / max(resonance, 0.3)
        a1 = 1 / (1 + g * (g + k))
        a2 = g * a1
        a3 = g * a2
    }

    @inline(__always) mutating func process(_ input: Float) -> Float {
        let v3 = input - ic2
        let v1 = a1 * ic1 + a2 * v3
        let v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        switch kind {
        case .lowPass: return v2
        case .bandPass: return v1
        case .highPass: return input - k * v1 - v2
        }
    }
}
