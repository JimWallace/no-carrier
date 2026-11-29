import CarrierCore
import CarrierGen
import TestSupport
import Testing

/// A breach server's hardware (`BreachRigGenerator`).
@Suite struct BreachRigGeneratorTests {
    let pack: ContentPack
    let engine: BreachEngine

    init() throws {
        pack = try BundledContent.load()
        engine = BreachEngine(content: try #require(pack.breach))
    }

    func rig(seed: UInt64, role: String) throws -> (BreachServer, BreachServerRig) {
        let generator = BreachRigGenerator(content: pack)
        let (state, _) = engine.start(seed: seed, roleID: role) { generator.generate(seed: seed, server: $0) }
        return (state.server, try #require(state.server.rig))
    }

    @Test(arguments: ["kiosk", "corporate", "root"])
    func theHardwareComesFromTheTables(role: String) throws {
        let tables = try #require(pack.breach?.serverRig.role(role))
        for seed in UInt64(0)..<20 {
            let (server, rig) = try rig(seed: seed, role: role)
            let family = try #require(pack.osFamilies.first { $0.id == server.osID })
            #expect(family.cpus.contains(rig.cpu))
            #expect(tables.ramMB.contains(rig.ramMB))
            #expect(tables.lines.contains(rig.line))
            let orgs = pack.orgs.filter { tables.orgs.contains($0.id) }
            #expect(orgs.contains { org in org.secondNames.contains { rig.org.hasSuffix($0) } })
        }
    }

    @Test func drawingTheHardwareMovesNoDrawOfTheBreach() throws {
        let generator = BreachRigGenerator(content: pack)
        for seed in UInt64(0)..<20 {
            let (plain, _) = engine.start(seed: seed, roleID: "corporate")
            let (rigged, _) = engine.start(seed: seed, roleID: "corporate") {
                generator.generate(seed: seed, server: $0)
            }
            #expect(rigged.server.tags == plain.server.tags)
            #expect(rigged.hand == plain.hand)
            #expect(rigged.drawPile == plain.drawPile)
        }
    }

    /// The same seed gives the same server hardware.
    @Test func seed1993GivesThisCorporateHost() throws {
        let (_, rig) = try rig(seed: 1993, role: "corporate")
        #expect(
            rig
                == BreachServerRig(
                    org: "MERIDIAN TRUST", host: "ach-gw.meridian.com", cpu: "68040/33", ramMB: 24, line: "9600 BAUD"))
    }
}
