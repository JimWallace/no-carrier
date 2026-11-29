import CarrierCore
import CarrierMusic
import Foundation
import TestSupport
import Testing

@Suite struct MusicComposerTests {
    @Test func bundledMusicLoadsAndValidates() throws {
        let content = try BundledContent.load()
        let music = try #require(content.music)
        #expect(content.validateMusic(music).isEmpty)
        #expect(music.tracks.isEmpty)
    }

    /// The bundled rig's track, pinned: a change here changes what every
    /// player hears, so it should be on purpose.
    @Test func theBundledRigsTrackIsPinned() throws {
        let content = try BundledContent.load()
        let music = try #require(content.music)
        let rig = try #require(content.breach?.rig)
        let score = try #require(MusicComposer.score(seed: MusicSeed.rig(rig.parts), content: music))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let text = try #require(String(bytes: try encoder.encode(score), encoding: .utf8))
        let outcome = try Snapshot.compare(text, named: "bundled-rig-track")
        #expect(outcome == .matches, "\(outcome.message)")
    }

    @Test func theSameSeedComposesTheSameTrack() throws {
        let music = try #require(try BundledContent.load().music)
        for seed: UInt64 in [0, 7, 1993, 0xC0FF_EE00] {
            #expect(MusicComposer.score(seed: seed, content: music) == MusicComposer.score(seed: seed, content: music))
        }
        let tracks = Set((0..<40).compactMap { MusicComposer.score(seed: UInt64($0), content: music)?.root })
        #expect(tracks.count > 1)
    }

    @Test func aChangedRigChangesTheSeed() throws {
        let rig = try #require(try BundledContent.load().breach?.rig)
        var faster = rig.parts
        faster[0].name = "M486DX4/100"
        #expect(MusicSeed.rig(rig.parts) == MusicSeed.rig(rig.parts))
        #expect(MusicSeed.rig(faster) != MusicSeed.rig(rig.parts))
    }

    @Test func composedTracksArePlayable() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        let scores = (0..<64).compactMap { MusicComposer.score(seed: UInt64($0), content: music) }
        #expect(scores.count == 64)
        // A composed track passes the checks an authored one must.
        music.tracks = scores.enumerated().map { index, score in
            var named = score
            named.name = "TRACK \(index)"
            return named
        }
        #expect(content.validateMusic(music).isEmpty)
    }

    @Test func authoredTracksReplaceComposing() throws {
        var music = try #require(try BundledContent.load().music)
        let authored = try #require(MusicComposer.score(seed: 42, content: music))
        music.tracks = [authored]
        for seed: UInt64 in [1, 2, 3] {
            #expect(MusicComposer.score(seed: seed, content: music) == authored)
        }
    }

    @Test func badMusicIsRefused() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        var track = try #require(MusicComposer.score(seed: 1, content: music))
        track.hats = [1, 2]
        music.modes[0].steps = [0, 2, 3]
        music.progressions.append([0, 9])
        music.tempo.minBpm = 300
        music.tracks = [track]
        let errors = content.validateMusic(music)
        #expect(errors.count == 4, "\(errors)")
    }

    @Test func aRangeIsReadInPercent() {
        let range = MusicRange(low: 600, high: 3600)
        #expect(range.at(percent: 0) == 600)
        #expect(range.at(percent: 50) == 2100)
        #expect(range.at(percent: 150) == 3600)
    }
}
