import ArgumentParser
import CarrierCore

@main
struct Carrier: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "carrier",
        abstract: "NO CARRIER dev tools: generate, simulate, inspect rules, replay. The game is the Godot frontend.",
        version: CarrierVersion.current,
        subcommands: [
            GenCommand.self, SimCommand.self, RulesCommand.self, ReplayCommand.self, CrackCommand.self,
            BreachCommand.self,
        ]
    )
}
