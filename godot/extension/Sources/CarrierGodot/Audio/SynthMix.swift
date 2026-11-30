/// The four channels a render writes: the dry bus and the space bus (delay
/// and reverb in Godot), left and right.
struct SynthMix {
    var dryLeft: [Float]
    var dryRight: [Float]
    var spaceLeft: [Float]
    var spaceRight: [Float]

    init(count: Int) {
        dryLeft = Array(repeating: 0, count: count)
        dryRight = dryLeft
        spaceLeft = dryLeft
        spaceRight = dryLeft
    }

    var count: Int { dryLeft.count }
}
