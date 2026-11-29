import SwiftGodot

/// The soundtrack's audio buses. `Music` takes the dry voices and ends in a
/// hard limiter; `MusicSpace` takes the pads, the arpeggio and the stingers
/// through a ping-pong delay and a reverb, and sends into `Music`. Godot's
/// own effects do this work, so the Swift synth makes only the notes.
final class MusicBuses {
    static let dryName = "Music"
    static let spaceName = "MusicSpace"
    private let delay = AudioEffectDelay()

    init() {
        let music = Self.bus(named: Self.dryName, send: "Master")
        if AudioServer.getBusEffectCount(busIdx: music) == 0 {
            // The synth leaves headroom for stingers: the limiter lifts it 3 dB
            // and holds the peaks at -1 dB. The lift is the limiter's pre-gain,
            // not the bus volume, because Godot applies a bus's volume after its
            // effects, which pushed the limited peaks back over 0 dB.
            let limiter = AudioEffectHardLimiter()
            limiter.preGainDb = 3
            limiter.ceilingDb = -1
            AudioServer.addBusEffect(busIdx: music, effect: limiter)
        }
        let space = Self.bus(named: Self.spaceName, send: Self.dryName)
        if AudioServer.getBusEffectCount(busIdx: space) == 0 {
            delay.dry = 1
            delay.tap1Active = true
            delay.tap1LevelDb = -9
            delay.tap1Pan = -0.6
            delay.tap2Active = true
            delay.tap2LevelDb = -14
            delay.tap2Pan = 0.6
            delay.feedbackActive = true
            delay.feedbackLevelDb = -12
            delay.feedbackLowpass = 3000
            AudioServer.addBusEffect(busIdx: space, effect: delay)
            let reverb = AudioEffectReverb()
            reverb.roomSize = 0.85
            reverb.damping = 0.45
            reverb.spread = 1
            reverb.predelayMsec = 30
            reverb.hipass = 0.15
            reverb.dry = 1
            reverb.wet = 0.4
            AudioServer.addBusEffect(busIdx: space, effect: reverb)
        }
    }

    /// The delay follows the tempo: a dotted 8th left, a quarter right.
    func keepTime(bpm: Double) {
        let beat = 60_000 / bpm
        delay.tap1DelayMs = min(1500, beat * 0.75)
        delay.tap2DelayMs = min(1500, beat)
        delay.feedbackDelayMs = min(1500, beat * 0.75)
    }

    func toggleMute() {
        let music = AudioServer.getBusIndex(busName: StringName(Self.dryName))
        guard music >= 0 else { return }
        let muted = !AudioServer.isBusMute(busIdx: music)
        AudioServer.setBusMute(busIdx: music, enable: muted)
        GD.print(muted ? "NO CARRIER: MUSIC OFF" : "NO CARRIER: MUSIC ON")
    }

    private static func bus(named name: String, send: String) -> Int32 {
        let existing = AudioServer.getBusIndex(busName: StringName(name))
        if existing >= 0 { return existing }
        AudioServer.addBus()
        let index = AudioServer.busCount - 1
        AudioServer.setBusName(busIdx: index, name: name)
        AudioServer.setBusSend(busIdx: index, send: StringName(send))
        return index
    }
}
