# NO CARRIER in Godot

The Godot frontend: a GDExtension written in Swift with
[SwiftGodot](https://github.com/migueldeicaza/SwiftGodot). It opens on the
code-cracking run (addendum 03): the board, the hand, the guesses, the
reward between servers, with keywords in card text bold and explained on
hover. `--mode contract` shows the map (a planning desk at night) and the
battle instead. It drives the pure engines in CarrierCore, and holds no
rule. It is the only frontend: the terminal frontend and the MCP server
were removed on 2026-11-29.

## Playing a crack

Click a card, then a slot, to play it there. Cards marked ON ITS OWN run when
clicked. Click two slots to swap them. A dial has arrows that turn it. GUESS
submits the board; HOLD ends the turn without one. Hover a bold word to see
what it means.

| Path | Holds |
|---|---|
| `project/` | The Godot project. Open this folder in Godot. `bin/` (the built library) and `content/` (a copy of the content JSON) are filled by the build and are not in git. |
| `project/export_presets.cfg` | The macOS app and iOS Xcode project exports, which CI runs. |
| `project/fonts/` | The desk's faces, with their licences beside them: Caveat (SIL OFL 1.1), Special Elite and Permanent Marker (Apache 2.0). |
| `extension/` | The Swift package that builds `libCarrierGodot`: the components in `Components/` (each takes plain values, so the gallery can show any state), the screens in `Screens/` that compose them, the soundtrack in `Audio/`, the gallery (`Gallery`) and the root node (`NoCarrierGame`). |
| `scripts/build-ios.sh` | Builds the extension for iPhone and iPad as `project/bin/ios/CarrierGodot.framework`, for the iOS export. Needs a Mac with Xcode. |
| `scripts/build.sh` | Fetches SwiftGodot, builds the library and copies it and the content into `project/`. |
| `scripts/fetch-swiftgodot.sh` | Fetches the pinned SwiftGodot into `extension/vendor/`. |
| `scripts/gallery.sh` | Saves a screenshot of each component sheet: every UI component in every state, for designing them one at a time. |
| `scripts/smoke.sh` | Loads the project in Godot without a window and checks that the game reaches a fight. CI runs it. |

## Play it on a Mac without building

CI builds the extension for macOS 14 and later, Intel and Apple Silicon.
SwiftGodot cannot run on macOS 13: its signal types use parameter packs in
generic types, which need the Swift runtime that ships with macOS 14.

### As an app

1. Download the `no-carrier-macos-app` artifact from the latest
   **Godot frontend** run on the pull request or on `main`, and unzip it,
   then unzip `NO-CARRIER-macos.zip` inside it.
2. The app is signed ad hoc, not notarized, so macOS blocks it the first
   time. Right-click `NO CARRIER.app`, choose **Open**, then **Open** again.
   Or clear the quarantine flag in Terminal, in that folder:

   ```bash
   xattr -dr com.apple.quarantine "NO CARRIER.app"
   ```

The export preset is `project/export_presets.cfg`. It opens in the default
mode, the breach; the testing options below work after `--` on the app's
executable, `NO CARRIER.app/Contents/MacOS/NO CARRIER`.

### As a Godot project

1. Install Godot 4.7.1, the standard build (not .NET), from
   <https://godotengine.org/download/archive/4.7.1-stable/>.
2. Download the `no-carrier-godot-macos` artifact from the latest
   **Godot frontend** run on the pull request or on `main`, and unzip it.
3. Clear the quarantine flag that macOS puts on a download. In Terminal, in
   the unzipped folder:

   ```bash
   xattr -dr com.apple.quarantine .
   ```

4. In Godot, choose **Import**, pick `project.godot` in that folder, and
   press **Run** (F5).

## Play it on an iPhone or iPad

CI exports an Xcode project for iOS 17 and later; you build it on a Mac
with Xcode and run it on your phone. A free Apple ID works, but iOS stops
an app signed that way after 7 days: run it from Xcode again. TestFlight
needs a paid Apple Developer Program membership.

1. Download the `no-carrier-ios-xcode` artifact from the latest
   **Godot frontend** run, and unzip it and `NO-CARRIER-ios-xcode.zip`
   inside it.
2. Open `NoCarrier.xcodeproj` in Xcode. Select the `NoCarrier` target,
   then **Signing & Capabilities**: tick **Automatically manage
   signing**, choose your **Personal Team**, and change the **Bundle
   Identifier** to one of your own (the team ID in the project is a
   placeholder).
3. Plug in the phone, pick it as the run destination, and press **Run**.
4. The first time, on the phone: **Settings → General → VPN & Device
   Management**, trust your developer certificate, and turn on
   **Developer Mode** if iOS asks.

The game was laid out for a mouse: a tap is a click, and the tooltips
that wait for the mouse to rest do not show.

To build the project yourself: `godot/scripts/build-ios.sh`, then export
the **iOS** preset from Godot.

## Build it yourself

You need Swift 6.4 and Godot 4.7.1. From the repository root:

```bash
godot/scripts/build.sh
```

Then open `godot/project` in Godot. The first import of a fresh project
crashes Godot as it quits (a known issue, in `docs/design/decisions.md`);
open the project again and it runs.

## The soundtrack

The music is synthesized while you play, in Swift, from a track composed
from your rig (`music.json`, and `CarrierMusic` in the main package).
Each place has its own style (the map's `desk`, a fight's `grid`, a
sysop's or the root's `sysop`), all in one key, and the music changes
style on the next downbeat. It follows the game: the alarm or the trace lifts the tempo and brightens it,
going deeper adds layers, a blow due at the end of the turn brings in a
rising tone, and root, a trace and jacking out each end it their own way.
Press **M** to mute it, or start with `--no-music`.

Synthesis needs an optimized build: build with `godot/scripts/build.sh
release` to play or record. A debug build can stutter.

## Options for testing

After `--` on the Godot command line, the game takes options that make a
run repeatable:

| Option | Does |
|---|---|
| `--mode breach\|regions\|crack\|contract` | The breach (the default), the region breach (addendum 05), the crack run, or a contract. `--role`, `--owned` and `--live` work for `regions` as for `breach`. |
| `--role kiosk\|corporate\|root` | The breach's server. |
| `--owned N` | The breach's owned neighbours (0 to 2), instead of the role's roll. |
| `--deck a,b,c` | The breach run starts with these programs (card ids from `breach.json`) instead of the starter deck. |
| `--server ID` | One crack against that server (`kiosk`, `corporate`, `root`) instead of the run. |
| `--crack-actions play:0:1,guess` | Sends these crack actions first (numbers from 0). Also `use:N`, `swap:A:B`, `turn:SLOT:SYMBOL`, `drop:N`, `hold`, `take:N`, `remove:N`, `skip`, `logout`. |
| `--hover X,Y` | Moves the mouse there after the clicks, so a screenshot shows the tooltip. |
| `--live card:1,slot:0,guess` | Plays these one at a time as a player would, with the animations, then quits. In a contract it takes the `--actions` words (`attack:1,play:0,end`), dial-in and hang-up included. For a crack also `dial:SLOT:1`, `drop` and any `--crack-actions` word; for a breach `card:N`, `end` and `jack`, and in a region breach `card:N@R` to drop card N on region R. `--live-gap S` sets the pause between them. |
| `--seed N` | Starts the run or the contract at seed `N`. |
| `--objective ID` | The contract's objective, by id from `objectives.json` (`takeover`, `exfiltration`, ...). Default: `takeover`. |
| `--actions attack:1,play:0,end` | Sends these actions first. Also `scan:N`, `claim`, `ghost`, `wait`, `take:N`, `skip`, `upgrade:N`, `logout`. |
| `--click X,Y` | Clicks at that point in the window, through Godot's input. Repeatable. |
| `--press X,Y`, `--move X,Y`, `--release X,Y` | Presses, moves and releases the mouse there, in order with the clicks: a drag. Each step waits for the cards to land, except while a card is held. |
| `--screenshot out.png` | Saves the window after the clicks, then quits. |
| `--quit` | Quits after the first frame. |
| `--no-crt` | Draws the screen without the CRT overlay (scan lines, glow, roll bar). |
| `--gallery NAME` | Shows one component sheet instead of the game: `cards`, `card-states`, `card-art`, `nodes`, `ice`, `fight-panels`, `bars`, `dialogs`. With `--mode breach`: `net`, a live NET panel for each card pattern, and `breach-cards`, every breach card. |
| `--no-music` | Starts without the soundtrack. In play, M mutes and unmutes it. |
| `--music-audition map:10:1@0,sysop:80:3@30` | Plays these moods instead of following the game: a place (`map`, `fight`, `sysop`, `breach`, `crack`) or a style by name (`foundry`), a stress (0 to 100) and a depth (0 to 3), from that many seconds in. For hearing and recording each style on its own. |

For example, a screenshot of the fight on node 1 at seed 1994:

```bash
godot --path godot/project -- --mode contract --seed 1994 --actions attack:1 --screenshot fight.png
```

## Recording a crack

Godot's Movie Maker mode writes every frame at a fixed rate, so a recording
is smooth even on a slow or headless machine (use `xvfb-run` on Linux):

```bash
godot --path godot/project --write-movie out/frame.png --fixed-fps 30 -- --seed 1994 --live card:1,slot:0,guess
```

With a PNG sequence Movie Maker also writes the sound, as `out/frame.wav`.
To join them into a video with sound:

```bash
ffmpeg -framerate 30 -i out/frame%08d.png -i out/frame.wav -c:v libx264 -crf 24 -pix_fmt yuv420p -c:a aac out/crack.mp4
```

