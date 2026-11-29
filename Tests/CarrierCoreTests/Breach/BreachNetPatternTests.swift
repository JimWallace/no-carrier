import CarrierCore
import Foundation
import TestSupport
import Testing

/// Each breach program names how it looks on the wire (`net`), which the
/// Godot NET panel plays. It is flavour, so no rule reads it; the content
/// must still name a known pattern for every card.
@Suite struct BreachNetPatternTests {
    @Test func everyBreachCardNamesAPattern() throws {
        let content = try #require(try BundledContent.load().breach)
        let missing = content.cards.filter { $0.net == nil }.map(\.id)
        #expect(missing.isEmpty, "cards with no net pattern: \(missing)")
    }

    @Test func everyPatternIsUsedByACard() throws {
        let content = try #require(try BundledContent.load().breach)
        let used = Set(content.cards.compactMap(\.net))
        let unused = BreachNetPattern.allCases.filter { !used.contains($0) }.map(\.rawValue)
        #expect(unused.isEmpty, "patterns no card uses: \(unused)")
    }

    @Test func anUnknownPatternDoesNotDecode() {
        let json = Data(#"{"id": "x", "name": "X", "cost": 1, "loud": 0, "net": "teleport"}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(BreachCard.self, from: json) }
    }
}
