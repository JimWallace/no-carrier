import CarrierCore
import CarrierMusic
import TestSupport
import Testing

@Suite struct MusicSectionTests {
    static let phrasing = MusicPhrasing(bars: 8, breakdownBars: 3, buildBars: 1, breakdownsBelow: 85)

    @Test func aPhraseGroovesBreaksDownBuildsAndDrops() {
        let sections = (0..<17).map { Self.phrasing.section(bar: $0, stress: 40) }
        #expect(
            sections == [
                .groove, .groove, .groove, .groove, .groove, .breakdown, .breakdown, .build,
                .drop, .groove, .groove, .groove, .groove, .breakdown, .breakdown, .build,
                .drop,
            ])
    }

    @Test func aHotLineNeverBreaksDown() {
        let sections = Set((0..<16).map { Self.phrasing.section(bar: $0, stress: 85) })
        #expect(sections == [.groove])
    }

    @Test func noBreakdownBarsMeansAlwaysGroove() {
        let steady = MusicPhrasing(bars: 8, breakdownBars: 0, buildBars: 0, breakdownsBelow: 101)
        #expect(Set((0..<16).map { steady.section(bar: $0, stress: 0) }) == [.groove])
    }

    @Test func aBuildLongerThanItsBreakdownIsRefused() throws {
        let content = try BundledContent.load()
        var music = try #require(content.music)
        #expect(content.validateMusic(music).isEmpty)
        music.styles[0].phrasing.buildBars = music.styles[0].phrasing.breakdownBars + 1
        #expect(content.validateMusic(music).count == 1)
    }
}
