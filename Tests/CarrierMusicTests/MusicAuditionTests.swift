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
        #expect(audition.mood(at: 29)?.context == .map)
        #expect(audition.mood(at: 30)?.context == .sysop)
        #expect(audition.mood(at: 999)?.stress == 80)
    }

    @Test(arguments: ["", "polka:1:1", "map:1", "map:a:1", "map:1:1@x", "map:1:1@-4"])
    func aBadAuditionIsRefused(text: String) {
        #expect(MusicAudition(text) == nil)
    }
}
