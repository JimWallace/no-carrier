import CarrierCore
import CarrierMusic
import Foundation
import SwiftGodot

/// The soundtrack in Godot. Two `AudioStreamGenerator` players, one per
/// bus (dry, and space with Godot's delay and reverb), both filled by the
/// Swift synth each frame from `pump()`. The game tells it the state and
/// the events after each action; it holds no rule and the rules never see
/// it. M mutes it.
///
/// The track is composed from the player's rig (`MusicSeed.rig`), so a run
/// keeps one sound until the rig changes.
final class MusicPlayer {
    private let synth: MusicSynth
    private let dry: AudioStreamPlayer
    private let space: AudioStreamPlayer
    private let buses: MusicBuses
    private var muteHeld = false
    private var lastBar = -1
    private let moods: MusicMoodThresholds

    /// Nil when the content has no music, or composes no track.
    init?(parent: Node, content: ContentPack) {
        guard let music = content.music else { return nil }
        let seed = MusicSeed.rig(content.breach?.rig.parts ?? [])
        guard let score = MusicComposer.score(seed: seed, content: music) else { return nil }
        moods = music.moods
        let rate = Float(AudioServer.getMixRate())
        synth = MusicSynth(
            score: score, arrangement: music.arrangement, phrasing: music.phrasing, tempo: music.tempo, rate: rate)
        buses = MusicBuses()
        dry = Self.player(bus: MusicBuses.dryName, rate: rate)
        space = Self.player(bus: MusicBuses.spaceName, rate: rate)
        parent.addChild(node: dry)
        parent.addChild(node: space)
        dry.play()
        space.play()
        GD.print("NO CARRIER: MUSIC \(score.name) ROOT \(score.root) \(score.mode.uppercased()) \(score.bpm) BPM")
    }

    private static func player(bus: String, rate: Float) -> AudioStreamPlayer {
        let stream = AudioStreamGenerator()
        stream.mixRate = Double(rate)
        stream.bufferLength = 0.15
        let player = AudioStreamPlayer()
        player.stream = stream
        player.bus = StringName(bus)
        return player
    }

    /// Fills both players with as much as they can take, once a frame, and
    /// reads the mute key.
    func pump() {
        let mute = Input.isKeyPressed(keycode: .m)
        if mute && !muteHeld { buses.toggleMute() }
        muteHeld = mute
        guard let dryPlayback = dry.getStreamPlayback() as? AudioStreamGeneratorPlayback,
            let spacePlayback = space.getStreamPlayback() as? AudioStreamGeneratorPlayback
        else { return }
        let frames = Int(min(dryPlayback.getFramesAvailable(), spacePlayback.getFramesAvailable()))
        guard frames > 0 else { return }
        let mix = synth.render(frames: frames)
        _ = dryPlayback.pushBuffer(frames: Self.packed(mix.dryLeft, mix.dryRight))
        _ = spacePlayback.pushBuffer(frames: Self.packed(mix.spaceLeft, mix.spaceRight))
        if synth.bar != lastBar {
            lastBar = synth.bar
            buses.keepTime(bpm: synth.bpm)
        }
    }

    private static func packed(_ left: [Float], _ right: [Float]) -> PackedVector2Array {
        PackedVector2Array(zip(left, right).map { Vector2(x: $0, y: $1) })
    }

    func follow(breach play: BreachPlay, events: [BreachEvent]) {
        synth.follow(MusicMood.breach(play.state, engine: play.engine, moods: moods))
        MusicCue.breach(events, content: play.content).forEach(synth.cue)
    }

    func follow(crack play: CrackPlay, events: [CrackRunEvent]) {
        synth.follow(MusicMood.crack(play.state, content: play.content))
        MusicCue.crack(events).forEach(synth.cue)
    }

    func follow(contract session: ContractSession) {
        synth.follow(MusicMood.contract(session.state, moods: moods))
        MusicCue.contract(session.lastEvents).forEach(synth.cue)
    }
}
