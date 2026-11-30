import CarrierCore
import CarrierMusic
import Testing

@Suite struct MusicAuditionTests {
    @Test func anAuditionReadsItsStepsInTimeOrder() throws {
        let audition = try #require(MusicAudition("sysop:80:3@30,map:10:1"))
        #expect(
            audition.steps == [
                .init(at: 0, mood: MusicMood(stress: 10, depth: 1, context: .map)),
                .init(at: 30, mood: MusicMood(stress: 80, depth: 3, context: .sysop)),
            ])
        #expect(audition.step(at: 29)?.mood.context == .map)
        #expect(audition.step(at: 30)?.mood.context == .sysop)
        #expect(audition.step(at: 999)?.mood.stress == 80)
        #expect(audition.steps.allSatisfy { $0.style == nil })
    }

    /// A place that is not one names a style, to hear it before any place
    /// plays it.
    @Test func anAuditionCanNameAStyle() throws {
        let audition = try #require(MusicAudition("foundry:60:2@5"))
        #expect(
            audition.steps == [.init(at: 5, mood: MusicMood(stress: 60, depth: 2, context: .sysop), style: "foundry")])
    }

    @Test(arguments: ["", ":1:1", "map:1", "map:a:1", "map:1:1@x", "map:1:1@-4"])
    func aBadAuditionIsRefused(text: String) {
        #expect(MusicAudition(text) == nil)
    }
}
