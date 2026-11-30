import CarrierCore
import Foundation
import TestSupport
import Testing

@testable import CarrierMusic

@Suite struct MusicComposerTests {
    @Test func bundledMusicLoadsAndValidates() throws {
        let content = try BundledContent.load()
        let music = try #require(content.music)
        #expect(content.validateMusic(music).isEmpty)
        let composed = music.styles.allSatisfy(\.tracks.isEmpty)
        #expect(composed)
    }

    /// The bundled rig's track, pinned: a change here changes what every
    /// player hears, so it should be on purpose.
    @Test func theBundledRigsTrackIsPinned() throws {
        let content = try BundledContent.load()
        let music = try #require(content.music)
        let rig = try #require(content.breach?.rig)
        let score = try #require(MusicComposer.score(seed: MusicSeed.rig(rig.parts), context: .breach, content: music))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let text = try #require(String(bytes: try encoder.encode(score), encoding: .utf8))
        let outcome = try Snapshot.compare(text, named: "bundled-rig-track")
        #expect(outcome == .matches, "\(outcome.message)")
    }

    @Test func theSameSeedComposesTheSameTrack() throws {
        let music = try #require(try BundledContent.load().music)
        for seed: UInt64 in [0, 7, 1993, 0xC0FF_EE00] {
            #expect(
                MusicComposer.score(seed: seed, context: .fight, content: music)
                    == MusicComposer.score(seed: seed, context: .fight, content: music))
        }
        let tracks = Set(
            (0..<40).compactMap { MusicComposer.score(seed: UInt64($0), context: .fight, content: music)?.root })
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
        for index in music.styles.indices {
            let style = music.styles[index]
            let scores = (0..<64).compactMap { MusicComposer.score(seed: UInt64($0), style: style, roots: music.roots) }
            #expect(scores.count == 64, "\(style.id)")
            // A composed track passes the checks an authored one must.
            music.styles[index].tracks = scores.enumerated().map { number, score in
                var named = score
                named.name = "TRACK \(number)"
                return named
            }
        }
        #expect(content.validateMusic(music).isEmpty)
    }

    @Test func authoredTracksReplaceComposing() throws {
        var music = try #require(try BundledContent.load().music)
        let authored = try #require(MusicComposer.score(seed: 42, context: .map, content: music))
        let index = try #require(music.styles.firstIndex { $0.id == music.styleIDs(for: .map).first })
        music.styles[index].tracks = [authored]
        for seed: UInt64 in [1, 2, 3] {
            #expect(MusicComposer.score(seed: seed, context: .map, content: music) == authored)
        }
    }

    @Test func badMusicIsRefused() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        var track = try #require(MusicComposer.score(seed: 1, context: .fight, content: music))
        track.hats = [1, 2]
        music.styles[0].modes[0].steps = [0, 2, 3]
        music.styles[0].progressions.append([0, 9])
        music.styles[0].tempo.minBpm = 300
        music.styles[0].tracks = [track]
        let errors = content.validateMusic(music)
        #expect(errors.count == 4, "\(errors)")
    }

    @Test func aContextMustNameStylesThatExist() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        music.contexts[0].styles = ["polka"]
        music.contexts.removeLast()
        #expect(content.validateMusic(music).count == 2)
    }

    @Test func aPatchStaysInItsRanges() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        music.styles[0].patch.arp.octave = 5
        music.styles[0].patch.kit.pump = 900
        #expect(content.validateMusic(music).count == 1)
    }

    /// The fight keeps the original sound: its style's patch is the synth's
    /// own defaults.
    @Test func theFightKeepsTheOriginalPatch() throws {
        let music = try #require(try BundledContent.load().music)
        let style = try #require(MusicComposer.style(seed: 1, context: .fight, content: music))
        let patch = style.patch
        #expect([patch.pad, patch.arp, patch.bass].allSatisfy { $0.percents.allSatisfy { $0 == 100 } })
        #expect(patch.kit.percents.allSatisfy { $0 == 100 })
    }

    /// Every place in the game composes a track, and one seed puts them all
    /// in one key, so the map and the fight of a run sound like one piece.
    @Test func oneSeedIsOneKeyEverywhere() throws {
        let music = try #require(try BundledContent.load().music)
        for seed: UInt64 in [0, 7, 1993, 0xC0FF_EE00] {
            let scores = MusicContext.allCases.compactMap {
                MusicComposer.score(seed: seed, context: $0, content: music)
            }
            #expect(scores.count == MusicContext.allCases.count)
            #expect(Set(scores.map(\.root)).count == 1)
        }
    }

    /// The styles are distinct: the map is slower than the fight.
    @Test func theMapIsSlowerThanTheFight() throws {
        let music = try #require(try BundledContent.load().music)
        for seed: UInt64 in 0..<20 {
            let map = try #require(MusicComposer.score(seed: seed, context: .map, content: music))
            let fight = try #require(MusicComposer.score(seed: seed, context: .fight, content: music))
            #expect(map.bpm < fight.bpm)
        }
    }

    /// The boss is the band: each run draws one of its styles, a riff with
    /// written bars, and over enough runs both.
    @Test func theBossIsTheBand() throws {
        let music = try #require(try BundledContent.load().music)
        let picks = try (0..<40).map { seed in
            try #require(MusicComposer.style(seed: UInt64(seed), context: .sysop, content: music))
        }
        #expect(Set(picks.map(\.id)) == Set(music.styleIDs(for: .sysop)))
        #expect(picks.allSatisfy { $0.beat == .rock && $0.riff?.cells != nil })
    }

    @Test func aSeedPicksAmongSeveralStyles() throws {
        var music = try #require(try BundledContent.load().music)
        let index = try #require(music.contexts.firstIndex { $0.context == .fight })
        music.contexts[index].styles = music.styles.map(\.id)
        let picks = Set(
            (0..<40).compactMap { MusicComposer.style(seed: UInt64($0), context: .fight, content: music)?.id })
        #expect(picks.count > 1)
        #expect(
            MusicComposer.style(seed: 5, context: .fight, content: music)
                == MusicComposer.style(seed: 5, context: .fight, content: music))
    }

    @Test func aRangeIsReadInPercent() {
        let range = MusicRange(low: 600, high: 3600)
        #expect(range.at(percent: 0) == 600)
        #expect(range.at(percent: 50) == 2100)
        #expect(range.at(percent: 150) == 3600)
    }

    /// A power chord is the root, a perfect fifth, the octave and the
    /// fifth above, whatever the mode: on locrian's flat-five degree too.
    @Test func aPowerChordAlwaysHasAPerfectFifth() {
        let locrian = [0, 1, 3, 5, 6, 8, 10]
        #expect(MusicComposer.powerChord(degree: 0, steps: locrian) == [0, 7, 12, 19])
        #expect(MusicComposer.powerChord(degree: 4, steps: locrian) == [6, 13, 18, 25])
    }

    /// A style with a riff chugs on the downbeat and rings open only on its
    /// chugs; a style without one composes no riff.
    @Test func onlyARiffStyleComposesARiff() throws {
        let music = try #require(try BundledContent.load().music)
        for style in music.styles {
            for seed: UInt64 in 0..<20 {
                let score = try #require(MusicComposer.score(seed: seed, style: style, roots: music.roots))
                guard style.riff != nil else {
                    #expect(score.riff == nil && score.riffOpen == nil, "\(style.id)")
                    continue
                }
                let riff = try #require(score.riff)
                #expect(riff.first == 0, "\(style.id)")
                #expect((score.riffOpen ?? []).allSatisfy(riff.contains), "\(style.id)")
            }
        }
    }

    /// A power-chord style composes power chords.
    @Test func aPowerStyleVoicesPowerChords() throws {
        let music = try #require(try BundledContent.load().music)
        let style = try #require(music.styles.first { $0.voicing == .power })
        let score = try #require(MusicComposer.score(seed: 3, style: style, roots: music.roots))
        #expect(score.chords.allSatisfy { $0[1] - $0[0] == 7 && $0[2] - $0[0] == 12 })
    }

    @Test func aBadRiffIsRefused() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        let index = try #require(music.styles.firstIndex { $0.riff != nil })
        music.styles[index].riff?.depth = 4
        var track = try #require(MusicComposer.score(seed: 1, style: music.styles[index], roots: music.roots))
        track.riffOpen = [16]
        music.styles[index].tracks = [track]
        #expect(content.validateMusic(music).count == 2)
    }

    /// A riff with written bars plays two of them, and the bass its own
    /// written bars, both picked by the seed.
    @Test func writtenBarsComeFromTheStyle() throws {
        let music = try #require(try BundledContent.load().music)
        let style = try #require(music.styles.first { $0.riff?.cells != nil && $0.bassCells != nil })
        let cells = try #require(style.riff?.cells)
        let bassCells = try #require(style.bassCells)
        for seed: UInt64 in 0..<20 {
            let score = try #require(MusicComposer.score(seed: seed, style: style, roots: music.roots))
            let riff = try #require(score.riffNotes)
            let bass = try #require(score.bassNotes)
            #expect(riff.count == 2 && riff.allSatisfy(cells.contains))
            #expect(bass.count == 2 && bass.allSatisfy(bassCells.contains))
            #expect(score.riff == riff[0].indices.filter { riff[0][$0] != nil })
        }
    }

    @Test func badWrittenBarsAreRefused() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        let index = try #require(music.styles.firstIndex { $0.riff?.cells != nil })
        // A riff bar must open on the downbeat and have 16 steps.
        music.styles[index].riff?.cells = [[nil, 0] + Array(repeating: nil, count: 14)]
        music.styles[index].bassCells = [[0, 30]]
        #expect(content.validateMusic(music).count == 2)
    }

    /// A bass that doubles the riff needs written riff bars, and a style
    /// with it composes the riff's bars and no bass bars of its own.
    @Test func aDoublingBassFollowsTheWrittenRiff() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        let index = try #require(music.styles.firstIndex { $0.riff?.bassDoubles == true })
        let score = try #require(MusicComposer.score(seed: 9, style: music.styles[index], roots: music.roots))
        #expect(score.riffNotes?.count == 2)
        #expect(score.bassNotes == nil)
        music.styles[index].riff?.cells = nil
        #expect(content.validateMusic(music).count == 1)
    }

    @Test func anAuthoredTracksWrittenBarsAreChecked() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        var track = try #require(MusicComposer.score(seed: 2, context: .fight, content: music))
        track.riffNotes = [[0, 25] + Array(repeating: nil, count: 14)]
        track.bassNotes = [[0]]
        music.styles[0].tracks = [track]
        #expect(content.validateMusic(music).count == 1)
    }

    /// The map and the fight have written themes: each run plays two of
    /// their style's bars.
    @Test func theMapAndTheFightHaveThemes() throws {
        let music = try #require(try BundledContent.load().music)
        for context in [MusicContext.map, .fight] {
            for seed: UInt64 in 0..<10 {
                let style = try #require(MusicComposer.style(seed: seed, context: context, content: music))
                let cells = try #require(style.lead?.cells, "\(context)")
                let score = try #require(MusicComposer.score(seed: seed, style: style, roots: music.roots))
                let lead = try #require(score.leadNotes)
                #expect(lead.count == 2 && lead.allSatisfy(cells.contains), "\(context)")
            }
        }
    }

    @Test func aBadLeadIsRefused() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        let index = try #require(music.styles.firstIndex { $0.lead != nil })
        // A chord tone above 11 is out of the lead's range.
        music.styles[index].lead?.cells = [[12] + Array(repeating: nil, count: 15)]
        #expect(content.validateMusic(music).count == 1)
    }

    @Test func aRegionFightRoleMustBeABreachRole() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        music.moods.regionFightRoles = ["kiosk", "toaster"]
        #expect(content.validateMusic(music).count == 1)
    }
}
