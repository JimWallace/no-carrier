# NO CARRIER

A hacking deckbuilder set in an alt-1990s, with a green-phosphor look.
Working title.

You sit at a beige computer in the mid-90s. Each contract sends you into a
small corporate network. You take it over node by node while the sysop fights
back and a global Trace meter climbs. Each node you break into is a card
fight, played with the programs in your cyberdeck. Take the root node and you
win. Let Trace fill and you get NO CARRIER.

The design brief is [docs/design/kickoff.md](docs/design/kickoff.md).

## Play

The game is the Godot frontend in `godot/`. Build it and open the project in
Godot 4.7; [godot/README.md](godot/README.md) has the steps, the Mac download
and the launch options for screenshots and recordings.

```bash
godot/scripts/build.sh
```

## Build and test the engine

The rules, the content and the generators are a Swift package. Needs Swift
6.4 on macOS 15 or later, or Linux.

```bash
swift build
```

```bash
swift test
```

`carrier` holds the dev tools, not the game:

```bash
swift run carrier --help
```

Print some generated machines:

```bash
swift run carrier gen --seed 1994 --count 6
```

Play many contracts headless with a bot, to check the tuning. Use a release
build; 500 contracts take about a second.

```bash
swift build -c release
```

```bash
.build/release/carrier sim --runs 500 --bot greedy
```

`carrier crack --sim N` and `carrier breach --sim N` do the same for the two
prototypes. `carrier rules` prints the composed rules, and `carrier replay
FILE` plays a replay file again and prints its event log. `--content DIR`
uses a copy of `Sources/CarrierContent/Content/` for tuning without a
rebuild.

## Status

A prototype, built milestone by milestone and playtested between them. See
the milestone table in [CLAUDE.md](CLAUDE.md).
