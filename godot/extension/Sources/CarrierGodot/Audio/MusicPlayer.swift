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
/// The tracks are composed from the player's rig (`MusicSeed.rig`), so a
/// run keeps one sound until the rig changes: one track for each place in
/// the game (the map, a fight, a sysop's fight, the breach, the crack),
/// each in its own style and all in one key. The mood names the place, and
/// the synth moves to its track on the next downbeat.
///
/// An audition (`--music-audition`) holds a list of moods on a clock
/// instead of following the game, to hear each style on its own.
final class MusicPlayer {
    private let synth: MusicSynth
    private let tracks: [MusicContext: (score: MusicScore, style: MusicStyle)]
    private var context: MusicContext
    /// The style playing, which an audition can set apart from any place.
    private var styleID: String
    private let music: MusicContent
    private let seed: UInt64
    private let audition: MusicAudition?
    /// The audition's mood last applied.
    private var auditioned: MusicAudition.Step?
    private let dry: AudioStreamPlayer
    private let space: AudioStreamPlayer
    private let buses: MusicBuses
    private var muteHeld = false
    private var lastBar = -1
    private let moods: MusicMoodThresholds

    /// Nil when the content has no music, or composes no track.
    init?(parent: Node, content: ContentPack, start: MusicContext, audition: MusicAudition? = nil) {
        guard let music = content.music else { return nil }
        let seed = MusicSeed.rig(content.breach?.rig.parts ?? [])
        var tracks: [MusicContext: (score: MusicScore, style: MusicStyle)] = [:]
        for place in MusicContext.allCases {
            guard let style = MusicComposer.style(seed: seed, context: place, content: music),
                let score = MusicComposer.score(seed: seed, style: style, roots: music.roots)
            else { continue }
            tracks[place] = (score, style)
            GD.print(
                "NO CARRIER: MUSIC \(place.rawValue.uppercased()) \(style.id.uppercased()) ROOT \(score.root) "
                    + "\(score.mode.uppercased()) \(score.bpm) BPM")
        }
        let opening = audition?.steps.first
        if let id = opening?.style, music.style(id) == nil {
            GD.printErr("NO CARRIER: MUSIC AUDITION: NO STYLE \(id.uppercased())")
            return nil
        }
        let first = opening?.mood.context ?? start
        guard
            let track = opening?.style.flatMap({ id in
                music.style(id).flatMap { style in
                    MusicComposer.score(seed: seed, style: style, roots: music.roots).map { (score: $0, style: style) }
                }
            }) ?? tracks[first]
        else { return nil }
        self.tracks = tracks
        self.music = music
        self.seed = seed
        styleID = track.style.id
        context = first
        if opening?.style != nil {
            GD.print(
                "NO CARRIER: MUSIC AUDITION \(track.style.id.uppercased()) ROOT \(track.score.root) "
                    + "\(track.score.mode.uppercased()) \(track.score.bpm) BPM")
        }
        self.audition = audition
        moods = music.moods
        let rate = Float(AudioServer.getMixRate())
        synth = MusicSynth(score: track.score, style: track.style, rate: rate)
        buses = MusicBuses()
        dry = Self.player(bus: MusicBuses.dryName, rate: rate)
        space = Self.player(bus: MusicBuses.spaceName, rate: rate)
        parent.addChild(node: dry)
        parent.addChild(node: space)
        dry.play()
        space.play()
    }

    /// Stops the soundtrack for good, for the menu. The player is spent
    /// after it: drop it, as `toMenu` does, and do not pump it again.
    func stop() {
        for player in [dry, space] {
            player.stop()
            player.queueFree()
        }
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
        auditionStep()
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
        guard audition == nil else { return }
        if play.state.board != nil, let contest = play.content.regions {
            follow(MusicMood.region(play.state, engine: play.engine, contest: contest, moods: moods))
            MusicCue.region(events).forEach(synth.cue)
            return
        }
        follow(MusicMood.breach(play.state, engine: play.engine, moods: moods))
        MusicCue.breach(events, content: play.content).forEach(synth.cue)
    }

    func follow(crack play: CrackPlay, events: [CrackRunEvent]) {
        guard audition == nil else { return }
        follow(MusicMood.crack(play.state, content: play.content))
        MusicCue.crack(events).forEach(synth.cue)
    }

    func follow(contract session: ContractSession) {
        guard audition == nil else { return }
        follow(MusicMood.contract(session.state, moods: moods))
        MusicCue.contract(session.lastEvents).forEach(synth.cue)
    }

    /// Follows `mood`, and moves to its place's track when the place changes.
    /// An ending (a win, a trace, a jack-out) plays out in the style it
    /// happened in.
    private func follow(_ mood: MusicMood) {
        if mood.scene == .playing || mood.scene == .between, let track = tracks[mood.context],
            mood.context != context || track.style.id != styleID
        {
            context = mood.context
            styleID = track.style.id
            synth.switchTo(score: track.score, style: track.style)
        }
        synth.follow(mood)
    }

    /// The audition's mood at the synth's clock, when it has changed.
    private func auditionStep() {
        guard let audition else { return }
        let step = audition.step(at: synth.clock / max(1, Int(synth.rate)))
        guard let step, step != auditioned else { return }
        auditioned = step
        guard let id = step.style else {
            follow(step.mood)
            return
        }
        guard let style = music.style(id), let score = MusicComposer.score(seed: seed, style: style, roots: music.roots)
        else {
            GD.printErr("NO CARRIER: MUSIC AUDITION: NO STYLE \(id.uppercased())")
            follow(step.mood)
            return
        }
        if id != styleID {
            styleID = id
            synth.switchTo(score: score, style: style)
            GD.print(
                "NO CARRIER: MUSIC AUDITION \(id.uppercased()) ROOT \(score.root) \(score.mode.uppercased()) \(score.bpm) BPM"
            )
        }
        synth.follow(step.mood)
    }
}
