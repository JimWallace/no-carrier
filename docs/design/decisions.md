# Decisions log

Choices made where `kickoff.md` is ambiguous, and changes after playtests.
Newest last. Each entry names the brief section it refines. When this file
and the brief disagree, this file wins.

## M0 — Bootstrap (2026-11-27)

- **Repository tooling comes from Chickadee.** Kept: the `CLAUDE.md`
  conventions (Swift 6 strict settings, typed errors, no force unwraps,
  Swift Testing only), swift-format and SwiftLint with `--strict`, the
  guard scripts with self-test fixtures, the review agents
  (`diff-reviewer`, `test-runner`, `lint-guard`, `docs-audit`), the
  format and pre-push hooks, the session-start Swift install, changelog
  fragments, Dependabot with cooldowns, SHA-pinned actions, and a slim
  nightly steward. Left out: everything web, LTI, course, database, Docker,
  deploy, JupyterLite and UI-specific; the mutation, coverage and
  dead-code workflows (add them when the code is large enough to need
  them).
- **Versioning: changelog fragments, no auto-release.** There is nothing to
  deploy, so the maintainer cuts releases by hand with
  `scripts/assemble-release.sh` (the maintainer's choice).
- **No test-edit hook while prototyping** (the maintainer's choice). Golden
  snapshots change with every rule change, and a prompt on each would cost
  more than it protects.
- **Steward: the slim version** (the maintainer's choice): a red `main`,
  failed Dependabot updates, Swift pins, a monthly docs audit. It never
  changes a game rule or a number.
- **Chickadee has no issue or PR templates**, so there were none to copy.
- **No license file.** Chickadee's MIT license was not copied: the license
  for a game that may ship on Steam is the maintainer's decision.
- **Content lives in `Sources/CarrierContent/Content/`, not a root
  `Resources/` folder** (§8, repo layout). SwiftPM can bundle resources only
  from inside a target's directory. A small `CarrierContent` target owns the
  JSON and the Foundation-based loader, so `CarrierCore` and `CarrierGen`
  stay free of Foundation.
- **CI image `swift:6.4-noble`** for every Linux job, and swiftly on
  `macos-latest`. The SwiftLint plugin binary does not start on newer
  Ubuntu images (it links `libxml2.so.2`).

## M1 — Core types and the procgen readout (2026-11-27)

- **PRNG: xoshiro256\*\*, seeded through SplitMix64** (§8). It does not
  conform to `RandomNumberGenerator`, so the standard library's bounded
  draws and shuffles (whose algorithms are not promised across releases)
  cannot take it. Bounded draws use Lemire's method with rejection; the
  shuffle is Fisher-Yates. `PRNGTests` pins the first outputs, checked
  against an independent reimplementation.
- **Seed derivation: FNV-1a of the label, mixed with the parent by
  SplitMix64** (§6). Seeds print as `0x` and 16 hex digits; `--seed`
  takes that form or decimal.
- **Effects are JSON objects with an `op`** (§8), for example
  `{"op": "damage", "amount": 3, "hits": 2}`. SUDO is
  `ifLayer(auth, then: 10 damage, else: 4 damage)`, which is the brief's
  "4, +6 on AUTH".
- **A card's rules text is generated from its effects**, so the text cannot
  drift from what the card does.
- **ICE patterns are lists of steps, each a list of intents** (§4), so
  BLACKICE's "ATTACK 5 + HARDEN 3" is one step.
- **Each OS family names the CPUs it runs on** (§6): PANES and LINNET on
  M486DX2/66 and PENTAGON 90, LUNARIS on SPARK-10, CORTLAND on 68040/33 and
  POWERCHIP 601, OPENVAULT on OMEGA 21064. Flavour, and it ties CPU tier to
  the family.
- **Each role has its own RAM, modem, layer-HP and ICE pools** in
  `tuning.json` (§4, §6). Neutral machines never get BLACKICE; ROOT is
  always OPENVAULT at 64 MB and 28.8K baud.
- **RAM scales layer HP by one HP per 16 MB** (§6 says "scales layer HP"
  and gives no number). ROOT's ranges are 26/26/20, so with 64 MB it comes
  to the brief's 30/30/24.
- **CPU tiers** (§6): every ICE program carries out one pattern step per
  turn at tiers 1 and 2, and two at tier 3. "Stronger ICE" at tier 2 is
  +2 on every ATTACK intent. Both numbers are in `tuning.json`.
- **Filesystems**: the family's fixed paths, 2 to 4 user homes and 1 to 3
  org files, from a child seed (`filesystem`) so they can be generated
  lazily. 8.3 systems get 8.3 file names.
- **No real product names in content.** Two path strings that named real
  systems were changed before the first commit.
- **`GameState`, `Action` and `Event` arrive with the fight in M2**, where
  they have rules to carry. M1 ships the PRNG, the content types and
  loader, and the generator.

## M2 — One fight (2026-11-27)

- **The reducer is `Engine(content:).apply(action, to: state)`** (§8). The
  brief's signature has no content parameter; the engine holds the content
  pack instead of copying it into every state.
- **`GameState` is one fight in M2.** M3 adds the network around it.
- **Turn order** (§4): at the start of a turn Proxy and HONEYPOT reset,
  cycles refill (plus CRON), five cards are drawn, then each daemon fires
  in the order it started. `END` fires malware left in hand (TRACER),
  discards the hand, runs the ICE, and starts the next turn.
- **Hand limit 10** (`rig.maxHandSize`). A draw into a full hand stops.
- **Damage**: an exploit hit adds KEYLOGGER's bonus first, then the weak or
  resist percent, rounded down. A tag the OS is weak to beats one it
  resists. Multi-hit cards apply this per hit. DICTIONARY is one hit of
  5 x cycles. Daemon and HONEYPOT damage is not an exploit and takes no
  modifier.
- **Carry-over** (§4): excess carries from FIREWALL into AUTH only. Excess
  past AUTH is lost. Non-PAYLOAD damage on KERNEL is blocked and logged
  ("KERNEL BLOCKS 6: NEEDS PAYLOAD").
- **ICE effective numbers**: CLOAK's −1 comes off a TRACE intent before the
  modem multiplier; the tier-2 attack bonus is added to the printed
  number. The telegraph shows these effective numbers, as Slay the Spire
  shows final damage.
- **HONEYPOT** hits back once, on the first ICE attack after it is played;
  two HONEYPOTs add up into one bigger hit.
- **WATCHDOG** purges the daemon with the most RAM, the oldest on a tie,
  into the discard pile.
- **HARDEN** adds to the current layer and raises its bar's maximum.
- **DEFRAG** deletes malware from the hand first, then the discard pile.
- **SPOOF at Trace 0** does nothing and logs nothing.
- **Endings**: capture wins a tie with a trace-out in the same action.
  LOGOUT that fills Trace is NO CARRIER, not a logout. Integrity 0 ends the
  run (the brief's default).
- **Sandbox PAYLOAD**: against a machine with a KERNEL, `carrier fight`
  adds `sandbox.payloadVersusKernel` (3) PAYLOAD cards to the starter deck,
  because the sandbox has no VIRUS nodes. `--payload N` overrides it.
- **Both input modes are always on** (§7, open question 5): a digit on an
  empty prompt plays at once; anything else types a command, Tab
  completes it against the hand and the commands, a unique prefix is
  enough, Return submits. A name that is a card but not in hand gets
  "NOT IN HAND"; nonsense gets "?SYNTAX ERROR".
- **The screen fits a 24-row terminal**; on a taller one the log grows.
  Cards that cannot run now are dimmed. Trace blinks at 75% and over.
- **Replays**: `carrier fight --record FILE` writes the seed, role, PAYLOAD
  count and every action after each action; `carrier replay FILE` plays it
  back. Rejected actions are recorded too; they change nothing.
- **No bitmap font yet** (§7). It is a Godot-era asset; the TUI uses the
  terminal's font.

### Found while building M2 (for the playtest)

- **A KERNEL behind GATEKEEPERs can stall forever.** In the sysop golden
  transcript (seed 2600), two GATEKEEPERs add HARDEN 10 every other turn.
  The KERNEL reaches 20 before the three PAYLOADs come round, and nothing
  attacks or traces, so the fight neither ends nor threatens. Trace drift
  is per network tick, not per fight turn, so nothing in a fight forces the
  player out. Options for after the playtest: a per-turn Trace drift inside
  fights, a cap on HARDEN, or no GATEKEEPER pairs.

### After the M2 engine review

- **CLOAK's reduction is fixed for the whole ICE phase**, as it stood when
  END was pressed, so the TRACE the telegraph shows is the TRACE that
  lands even if WATCHDOG purges CLOAK first.
- **A hit reduced to 0** (a resisted 1, DICTIONARY at 0 cycles) logs
  "FIREWALL -0" instead of nothing.
- **A fight that starts at full Trace or 0 Integrity ends before turn 1.**
  This matters in M3, where both come in from the contract.
- **Validation** now refuses negative percents, a CPU tier with fewer than
  one intent per turn, and other negative tuning values.
- **The prompt reads only 0 to 99 as a card number.**

## M3 — One contract (2026-11-27)

Built at the maintainer's request before the M2 playtest, so the M2
playtest questions still stand.

- **Two reducers.** `Engine` stays the fight reducer and `GameState` stays
  one fight (the sandbox). `ContractEngine` is the contract reducer: it
  takes `ContractAction`s, holds the running fight inside
  `ContractPhase.fight`, and returns `ContractEvent`s, which wrap fight
  events in `.fight`. A Godot frontend reads one stream.
- **Map templates are one file, `maps.json`**, not `maps/*.json` (§8). Three
  templates (`spine` 9 nodes, `fork` 10, `ring` 9). Nodes sit on a 5 by 4
  grid and links join grid neighbours only, so the 40-column map draws them
  with `-` and `|`. Nodes are numbered 0 to 9; the player types the number.
  Validation checks one ENTRY, one ROOT, the grid and that every node can
  be reached.
- **Node types**: ENTRY and ROOT are fixed in the template; the rest are
  drawn from weights in `tuning.json` (RELAY 3, REPAIR 2, VIRUS 3, DATA 2).
  When no neutral VIRUS lands within 2 hops of ENTRY, the lowest-numbered
  open neutral node within 2 hops becomes one (§3).
- **One org per contract.** Every machine in a network shares the org; each
  node has its own seed (`node/N`), so its machine is the same whatever is
  generated first. Machines are generated when the network is, not lazily:
  the sysop changes them, so they are state.
- **ROOT runs THE OPERATOR** first (`requiredICE`), plus pool ICE for the
  rest of its count. THE OPERATOR's second pattern (`phaseTwo`) starts from
  its first step once the machine is down to its KERNEL: more Trace, and it
  injects TRACER (§4, "TRACE ramps in phase 2").
- **Tick order** (§3): the player's action (bandwidth 1), the fight and its
  loot, production (REPAIR, VIRUS in node order), the announced sysop
  intent, the next announcement, Trace +3, the check.
- **A fight carries back** Integrity and Trace whatever the outcome. Played
  PAYLOAD leaves the deck; malware the ICE injected does not come back.
  LOGOUT leaves the node exactly as it was before the fight.
- **Capture**: the node is the player's; loot is 3 different cards from
  `network.rewardPool` (take one or skip). A DATA node first offers its
  upgrade, once (+1 CPU, +2 RAM, +4 Storage, +10 max Integrity, which
  also heals 10). Capturing ROOT wins at once, with no loot.
- **Storage full**: loot needs a card deleted first (the CLI asks for its
  deck number); VIRUS produces nothing and says so.
- **Sysop intents**: a weighted kind among those that have a target
  (CONTEST 3, HARDEN 2, SPAWN ICE 1, SWEEP 2), then a random target.
  CONTEST targets a player node linked to a sysop node, ENTRY included,
  and marks it at once; REINFORCE clears the mark. An intent whose target
  changed hands by the end of the tick fails and says so. SPAWN ICE stops
  at 3 programs.
- **A node the sysop takes back** stands again at full HP and gains a
  KERNEL if it had none. Losing ENTRY ends the contract (§3).
- **The map's number keys attack**: pressing 4 on the map is `ATTACK 4`.
  REINFORCE, WAIT and SCAN are typed. SCAN is free and shows the machine
  but not its weak and resist tags (PROBE still does that).

### Found while building M3

- **The greedy test bot never wins.** Over 40 seeds it flatlines 30 times
  and is traced 10 times. It plays cards in hand order and never chooses
  its loot, so this says little about a human, but it is the first
  balance signal for M4.
- **The GATEKEEPER stall from M2 also stalls a contract**, because Trace
  does not move during a fight. The bot logs out after 15 fight turns to
  get past it. A human would too, but it is still a fight with no
  pressure.

### After the M3 engine review

- **Trace is checked before a capture** (§3, step 6): a fight that captures
  a node, ROOT included, with Trace at its maximum ends the contract as NO
  CARRIER.
- **A captured node keeps its machine as it was before the fight.** HARDEN
  inside the fight does not carry into a node the sysop later takes back.
- **Templates are checked for the layout rules**: ROOT 3 or 4 hops from
  ENTRY, the sysop holding ROOT and 2 or 3 more nodes, and an open neutral
  node within 2 hops of ENTRY for the VIRUS rule.
- **Replays record accepted actions only.**

## Addendum 01 — Contract objectives (2026-11-27)

- **Adopted as the backlog after M4, not started.** `addendum-01-contracts.md`
  defines M5 to M9. Work on it waits for the M3 playtest and the
  maintainer's go-ahead. It resolves kickoff Open Question 1 (run
  structure) in favour of an open BBS contract board.
- **Content paths.** Where the addendum names `Resources/objectives.json`
  and `Resources/modifiers.json` (§8), the files go in
  `Sources/CarrierContent/Content/`, as the M0 entry decided for all
  content.

## M4 — Bots and `carrier sim` (2026-11-27)

- **A new pure target, `CarrierSim`**, holds the bots and the simulation.
  The purity guard covers it, so the same seed gives the same report.
  Percentages are integer tenths.
- **Two bots** (§8). `random` picks uniformly from the legal actions.
  `greedy` is a simple, sensible player: it reinforces, rests on REPAIR when
  Integrity is low, waits for PAYLOAD when every KERNEL in reach is too
  strong, and attacks the cheapest target it can break, favouring VIRUS,
  DATA and REPAIR. In a fight it probes, shields against the telegraphed
  attack, starts daemons, then hits hardest. It logs out after 12 turns.
  It takes loot that beats BRUTE.EXE and the CPU upgrade. It is a
  yardstick, not an expert.
- **Run `i` uses seed `Seed.derive(seed, "run/i")`**, so one run of a
  simulation can be played again on its own.
- **A contract that passes `--limit` actions (5000) counts as stalled.**
- **The report** gives the endings, the average Trace at the end, ticks,
  fights and logouts, ROOT attempts and runs lost at ROOT, captures per
  node type, loot taken and offered per card, and DATA upgrade picks.

### Found with the simulation

- **ROOT is not winnable as tuned.** Over 500 contracts the greedy bot
  reaches ROOT in 276 and loses all 276; it wins none. ROOT's OMEGA 21064 is
  tier 3, so every ICE acts twice, and 64 MB gives it three programs
  (THE OPERATOR and two more): about 30 damage a turn against 40
  Integrity. Experiments with `--content` are in
  `docs/playtest/2026-11-27-m4-sim.md`. No number was changed: this is for
  the M3 playtest to confirm.

## M5 — Foundations (2026-11-28)

The maintainer gave the go-ahead for Addendum 01 before the M3 playtest.

- **Objectives are data** (`objectives.json`). M5 ships TAKEOVER (start
  Alert 70, fog off, no GHOST: the MVP) and `infiltrate`, a **test
  objective** for M5 only (TAKEOVER's win, start Alert 0, fog on, GHOST
  allowed), so that Noise, Alert, access and fog can be played before M6
  adds EXFILTRATION. Remove or replace it then. The first objective in the
  file is the default, and a contract replay without an objective is
  TAKEOVER.
- **Noise** is a field on each card (`noise`, plus `noisePerCycle` for
  DICTIONARY). The addendum's "SPOOF: Noise 0 and Alert −2" is
  `"noise": -2`: a negative noise lowers Alert and does not count as noise
  for decay. SNIFFER.DMN and FIREWALL.DMN make their noise when played.
  The fight engine does not know about Noise; the contract reads each
  `cardPlayed` event, so Alert moves during the fight.
- **ACTIVE stays for the contract** (open question 2, default "no"). Cards
  can still lower the number; the state does not change. This is also what
  keeps TAKEOVER exactly the MVP: at Alert 70, a SPOOF would otherwise drop
  it to SUSPICIOUS.
- **Trace drift comes from the Alert state** (0, +1, +3), replacing
  `network.traceDrift`. A quiet tick (no noise) lowers Alert by 3 below
  ACTIVE; SCAN, capture and access count as noise.
- **Sysop intents by state.** DORMANT announces nothing. SUSPICIOUS:
  HARDEN and SPAWN ICE. The addendum also lists a SUSPICIOUS "SCAN" for the
  sysop, which it does not define, so it is left out. ACTIVE: every intent,
  and REVOKE on a node the player has access to (weight 2). REVOKE uses the
  same mark as CONTEST, and REINFORCE clears either.
- **GHOST is an objective switch** (`ghost`). When AUTH falls (the last
  layer before any KERNEL), the contract pauses on `accessChoice`: CLAIM
  fights on (or captures, when there is no KERNEL), GHOST leaves with access
  (+3 Alert) and the fight's costs, and no loot. The choice comes once per
  fight. A node with access can still be attacked, to claim it.
- **Fog.** `on`: ENTRY SCANNED, nodes linked to a foothold DETECTED, the
  rest HIDDEN. `partial`: everything DETECTED. Capturing or ghosting a node
  scans it and detects its neighbours; PROBE in a fight scans the node.
  ATTACK needs a node to be shown (DETECTED or SCANNED).
- **SCAN is now a network action** (a tick, +2 Alert, DETECTED nodes only).
  The free node readout that M3 called `SCAN` is now `INFO`, and shows only
  what the player knows.
- **JACK OUT** (typed in full, so it cannot happen by accident) ends the
  contract as a win when the objective is met, else as `jackedOut`. For
  TAKEOVER the contract is already won the moment ROOT falls.
- **Regression guard** (§8): `takeoverStillPlaysAsTheMVP` replays the M3
  golden transcript with the Alert lines left out, and it matches the M3
  snapshot unchanged. The sim gives TAKEOVER the same numbers as in M4.
- **A third sim bot, `ghost`**: the greedy bot, but it GHOSTs every node
  except VIRUS, REPAIR and ROOT, and weighs a point of noise as three of
  damage. Both reports now show the highest Alert state each run reached.

### Found while building M5

- **Quiet play barely exists as tuned.** On `infiltrate`, the loud greedy
  bot reaches ACTIVE in 97% of 500 runs and the quiet `ghost` bot in 87%
  (93% before the review found that it re-attacked the nodes it had
  ghosted).
  The starter deck is loud (four BRUTE.EXE at 2 each), a fight plays about
  ten cards, a capture adds 10, and decay needs a tick with no noise,
  which a tick with a fight never is. Levers for the playtest: lower
  noise on starter cards, decay that does not need a silent tick, or
  higher thresholds. No number was changed.

### After the M5 review

- **Alert decays before the sysop announces its next intent**, so a sysop
  that drops to DORMANT at the end of a tick announces nothing.
- **An accessed node can always be attacked, to claim it**, even when no
  linked node is a foothold any more.
- **The fog hides the sysop's moves on HIDDEN nodes** in the log and on the
  map ("ACTIVITY ON AN UNKNOWN NODE"). A DETECTED node's number shows.
- **`JACK OUT` must be typed in full**; a prefix of JACK is not enough.
- **The sim's bots REINFORCE a REVOKE too**, and the quiet bot no longer
  attacks a node it has ghosted unless owning it pays.


## M6 — Exfiltration (2026-11-28)

- **EXFILTRATION** (`objectives.json`): start Alert 0, fog on, GHOST
  allowed, a TARGET, and the win `exfiltrate` (copy the file, then
  JACK OUT). `infiltrate` stays as a test objective for the foundation
  tests.
- **The TARGET** is drawn at contract start from a PRNG of its own
  (`objective`), so TAKEOVER's draws do not move: any node but ENTRY and
  ROOT, at least 2 hops from ENTRY. It becomes a DATA node, its KERNEL is
  removed ("replaced by the TRANSFER"), its file is 6 to 12 MB, and it is
  DETECTED at the start. The map shows it as `$`.
- **The TRANSFER** is not a layer. A TARGET fight carries a
  `TransferProgress`: breaching every layer starts the copy instead of
  capturing the node, and no CLAIM or GHOST is offered there. At the start
  of each later turn it moves the modem's `transferMB` (2400: 1, 9600: 2,
  14.4K: 3, 28.8K: 4, in `hardware.json`). When it is complete the player
  LOGs OUT with the file (with LOGOUT's usual Trace cost); leaving earlier
  keeps nothing. Exploits do nothing once the layers are down.
- **ICE escalates** by `network.transferEscalation` (1) on every ATTACK and
  TRACE intent for each turn the copy has run.
- **Payout tier** by the Alert state at JACK OUT: DORMANT clean, SUSPICIOUS
  full, ACTIVE half. Cash and logs come with runs (M8); until then the
  tier is an event, a field on the state and a line in the sim report.
- **The four new cards** join loot on EXFILTRATION only, through the
  objective's `extraRewards`, so TAKEOVER's loot draws do not move.
  COMPRESS adds 3 MB to a running copy (nothing before it starts).
  SCRUB.SH is `"noise": -5` with exhaust, like SPOOF. GHOST.DMN is a
  daemon passive (`quietFirstCard`) that the contract reads: the first
  card played each fight turn while it runs makes no noise. NULL ROUTE
  cuts ICE TRACE intents by 2 until the next turn.
- **Bots**: on EXFILTRATION the greedy and ghost bots head for the TARGET
  (each hop away costs 15 in their target score), hold a running copy with
  proxies, COMPRESS and daemons, log out when it completes, and JACK OUT
  with the file.

### Found while building M6

- **EXFILTRATION is short and easy as tuned.** Over 500 runs the greedy
  bot wins 90% in about 4 ticks and 3 fights; the quiet bot wins 89% with
  more clean payouts (28% against 22%). The TARGET is only 2 hops from
  ENTRY and a 6 to 12 MB file at 2 to 4 MB a turn takes 2 to 6 turns.
  Addendum open question 4 asks whether EXFIL is too short; the sim says
  yes. Levers: a larger `minDistance`, bigger files, faster escalation.

### After the M6 review

- **Only TAKEOVER is won by a capture.** On EXFILTRATION, capturing a
  node after taking the file goes on as normal; the contract ends at
  JACK OUT, with its payout.
- **GHOST.DMN silences noise, not SCRUB.SH or SPOOF**: a negative noise
  card still lowers Alert when it is the first card of a turn.
- **The TARGET never gets a KERNEL**, even when the sysop takes it back.
  So a boss's second phase never starts on a TARGET; no boss runs there
  today (THE OPERATOR is ROOT's, and ROOT cannot be a TARGET).
- **A card whose effects change nothing says so** ("COMPRESS: NO EFFECT"):
  an exploit once every layer is down, COMPRESS with no running copy. It
  still costs its cycles and makes its noise.
- **A map with no node far enough for the TARGET** takes the farthest
  eligible node instead of leaving the contract unwinnable.
- **The random bot JACKs OUT once it has the file**, so the sim reads it
  fairly on EXFILTRATION.

## Addendum 02, §1 — Rule sets and mechanic flags (2026-11-28)

Only §1 is built. Implants, auto-pressure, ascension levels and REIMAGE
(§2 to §4) wait for the MVP playtest and the maintainer's go-ahead.

- **`RuleSet` = flags + tuning** (`CarrierCore/Rules/`). It is composed in
  five layers, in this order: base (`flags.json` defaults and
  `tuning.json`), difficulty, run stage, contract, overrides. A later layer
  wins. The difficulty and run-stage layers exist but are empty. A layer
  sets only flags today. Tuning changes join a layer when the first layer
  needs one (the ascension ladder, §4.2).
- **The rules are in the state.** `ContractState.rules` and
  `GameState.rules` hold the composed RuleSet. The contract and fight
  engines read every tuning number from it, not from `content.tuning`.
  Tests can change one number in the state. The generators
  (`NetworkGenerator`, `MachineGenerator`, `SandboxFight`) still read
  `content.tuning`: no layer changes generator tuning yet, and the network
  is generated before the rules are composed. Event text
  (`SysopIntent.label`, the SWEEP amount) also reads `content.tuning`: it is
  display only, and `ContractEvent.line(content:)` has no rules. Change
  both when a layer first changes those numbers.
- **Replay headers.** `ContractReplay.rules` and `FightReplay.rules` record
  the whole composed RuleSet. `carrier replay` plays a replay under its
  recorded rules. It says so when the recorded flags or tuning differ from
  this build's defaults.
  A replay without `rules` (older than this change) runs under the
  objective's defaults (a fight replay: the base layer). The format stays 1.
  In a recorded flag set, **a flag that the file does not name is off**:
  the mechanic did not exist when the replay was recorded. A flag name that
  this build does not know is an error.
- **`flags.json`** is in `Sources/CarrierContent/Content/`, as the M0 entry
  decided for all content. Each entry has `name`, `description`, `default`,
  `category` and `requires`. The names are a closed Swift enum,
  `MechanicFlag` (`Flag` is taken by ArgumentParser), so a rule cannot
  misspell one. Validation needs exactly one entry per flag, known names in
  `requires`, and default rules that keep every requirement for every
  objective.
- **`requires` means all of.** The addendum's example says "or" in §1 and
  "+" in §2. A flag that is on needs every flag in its list on. "One of" can
  be added when implants need it.
- **Objective requirements.** An objective also needs flags to be winnable:
  `exfiltrate` needs `transfer` and `jackOut`. This is code
  (`ObjectiveWin.requiredFlags`), because the win rule is code. `--unsafe`
  lets a broken requirement or an unwinnable objective through. It never
  lets an ascension above 0 through.

### The flags, and where each one lives

| Flag | Category | Default | What it switches | Off |
|---|---|---|---|---|
| `alert` | core | on | Noise, Alert, Alert states, drift by state, decay (M5) | Alert does not move; the sysop is ACTIVE for the whole contract, as in the MVP |
| `revoke` | core | on | The sysop's REVOKE intent (M5) | The sysop never announces REVOKE |
| `ghost` | contract | off | CLAIM or GHOST when AUTH falls (M5) | The node is captured as before |
| `fog` | contract | off | Fog of war (M5) | Every node SCANNED |
| `scan` | core | on | SCAN as a network action (M5) | SCAN is refused |
| `jackOut` | core | on | The JACK OUT action (M5) | JACK OUT is refused |
| `transfer` | contract | off | The objective's TARGET and its TRANSFER (M6) | No TARGET is marked |
| `objectiveLoot` | contract | off | The objective's `extraRewards` in the loot pool (M6) | Only the shared pool |

- **`ghost` requires `revoke`.** REVOKE is the sysop's answer to access, so
  it is the paired control (§1, "Paired mechanics").
- **The core flags are on by default**, because M5 and M6 already shipped
  them and every objective uses them. With `alert` off, TAKEOVER plays the
  M3 transcript exactly, with no line filtered
  (`takeoverWithoutAlertIsTheM3Transcript`).
- **The objective is the contract layer.** Its fields keep their meaning in
  `objectives.json`, and the contract layer reads them as flags:
  `ghost` sets `ghost`; a `fog` other than `off` sets `fog` (the field also
  gives the mode); a `target` sets `transfer`; non-empty `extraRewards` sets
  `objectiveLoot`. The layer sets all four flags, on or off, for every
  objective. `startAlert`, the fog mode, the target spec and the extra
  cards stay objective parameters. They do not move to `flags.json`. This
  keeps `objectives.json` unchanged for playtesters' `--content` copies and
  for the M7 work on the other branch.
- **A flag forced on without an objective parameter.** `--flag fog=on` on
  TAKEOVER uses the mode `on`. `--flag transfer=on` or
  `--flag objectiveLoot=on` on an objective without a target or extra cards
  has no effect: there is nothing to switch on.
- **`--ascension N`** is accepted on `play`, `sim` and `rules`, and refuses
  every value but 0.
- **`carrier rules`** prints each flag, its category and the layer that set
  it, the contract layer's parameters, headline tuning and every flag's
  description. `--json` prints the whole RuleSet as a replay records it.
- **`carrier sim --compare <flag>`** plays the same seeds with the flag on
  and off. Other `--flag` settings apply to both. Both rule sets are checked,
  so a comparison that breaks a requirement needs `--unsafe`.
- **No rule or tuning number changed.** The golden snapshots did not change.
  `carrier sim --runs 500 --seed 1994` gives 357 flatlined and 143 traced,
  as before.

### Found while building it

- **`--compare fog` shows no difference for the bots.** The bots read a
  DETECTED node's machine through the fog, and a HIDDEN node is never
  attackable anyway. Fog changes only what a human sees. For the sim to
  measure fog, the bots must stop reading what the player cannot see.
- **`--compare alert` on TAKEOVER shows no difference.** TAKEOVER starts at
  ACTIVE, which never ends, so Noise has no effect there. This is the
  addendum 01 regression guard seen from the other side.

## Playing on older Macs (2026-11-28)

- **The macOS floor is 13.0, not 15.0.** The M0 floor was a guess, and
  nothing in the code needs macOS 15. The maintainer's Mac runs macOS 13
  and cannot run the Swift 6.4 toolchain.
- **CI builds a playable copy.** The `macOS binary` workflow builds
  `carrier` for Intel and Apple Silicon with the 13.0 floor, packs it with
  its content bundle, checks the minimum macOS of each slice, runs the
  packed copy from another directory, and uploads it as the artifact
  `no-carrier-macos`. `docs/playtest/README.md` says how to run it.

## MCP playtest endpoint (2026-11-28)

- **`carrier mcp` is hand-written JSON-RPC 2.0 over Foundation**, not an
  SDK. It implements only `initialize`, `notifications/initialized`,
  `ping`, `tools/list` and `tools/call`, one message per line on stdio.
  That is a few hundred lines with no new dependency. Batches are refused:
  MCP 2025-06-18 removed them.
- **The terminal's pure parts moved to a library, `CarrierTerminal`.** A
  library cannot depend on the `carrier-cli` executable, and the server
  must draw the same screen a human sees. `MapScreen`, `FightScreen`,
  `PlaySession`, `FightSession`, the parsers, `Columns` and `Phosphor`
  moved unchanged, with `package` access. `carrier-cli` keeps the raw
  terminal, the loops and the commands.
- **The server lives in `CarrierMCP`** and drives `PlaySession` and
  `FightSession`, which drive `ContractEngine` and `Engine`. It holds no
  rule. The CLI subcommand reads stdin and writes stdout, nothing more.
- **Action ids are built from the action** (`attack-4`, `play-2`,
  `take-1-delete-5`), so the same action has the same id in every game.
  The menu lists only what the engines accept now. An id that is not legal
  still reaches the engine, so the refusal says why.
- **A refused input changes nothing**, the log included: the server keeps
  the session from before and returns the reason. A card that the fight
  engine refuses inside a contract is also undone, so it does not reach the
  replay (the terminal records it; see the playtest note).
- **The fog is the terminal's.** The map lists no HIDDEN node or link, a
  DETECTED node shows only its place, weak and resist are `???` until
  PROBE, and the draw pile is a count. A card's exploit tags are listed,
  because they are rules text, not hidden state.
- **The seed is shown from the start**, so a game can be reproduced. A
  client with a shell could run `carrier gen` with it and see past the fog.
  The runbook tells the playtest session not to; the server does not stop
  it.
- **The server runs the rules `carrier play` would.** `new_contract` takes
  `flags` (a list of `name=on` or `name=off`, the `--flag` syntax, applied
  in order) and `unsafe` (the `--unsafe` switch), and composes them with
  `RuleSet.compose` for the objective. A bad flag or a broken requirement
  is a tool error and starts no game. Without them, a contract runs its
  objective's defaults. The sandbox fight runs the base rules, as `carrier
  fight` does. Fight questions (the telegraph, a card that cannot run) go
  through `ContractEngine` in a contract and through `Engine` with the
  state's rules in the sandbox.
- **The view lists every flag and the ones changed.** The rules are public
  (`carrier rules` prints them), so the full view shows each flag on or
  off, and `flags_changed` lists the differences from the objective's
  defaults. `list_games` shows `flags_changed` too. The replay records the
  rules, so `carrier replay` plays a flagged game under the same rules.

### Found in the Claude playtest

See `docs/playtest/2026-11-28-claude-mcp.md`. In short: ROOT stays
unwinnable for a careful player; quiet play is easy on stealth contracts,
because a WAIT while DORMANT costs nothing; EXFILTRATION is short and easy;
the GATEKEEPER stall is real and the least fun part. No number was changed.

## Readable cards and map (2026-11-28, the maintainer's first playtest)

The maintainer could not see what each card does, or how to pick a node.

- **An ability vocabulary** (`CardAbility`, `AbilityGlossary` in
  CarrierCore): each card's effects, daemon, flags and noise become short
  keywords (`ATK 6`, `ATK 3x2`, `ATK 5/CYC`, `DEF 5`, `KERNEL 8`, `DRAW 2`,
  `TRACE -2`, `ATK 3/TURN`, `THORNS 4`, `MUTE 2`, `NOISE 2`, `SPENT`,
  `ONCE`, `DEAD`) and plain sentences. They are derived from the effects,
  so they cannot disagree with the rules. Every frontend uses them.
- **The hand is one card a line**: number, name, cost, headline. A card
  that cannot run says why first (`NO CYC: ATK 13`); it is no longer only
  dimmed, which some colour schemes hid.
- **A side panel at 80 columns or wider**: in a fight, every card in hand
  with its full rules (copies share an entry) and the keyword key; on the
  map, the deck. The game itself stays 40 columns.
- **`INFO N`** (or `? N`) in a fight prints one card's full rules; `HELP`
  prints the key.
- **The fight's title names the node** (`NODE 1: PANES 95`), so the jump
  from the map into a fight is clear.
- **The map shows the choice**: attackable nodes are in inverse video, and
  the line under the log says `PRESS 1 OR 4 TO ATTACK`.
- **A map key for the node letters** (E, R, H, V, D, X): on the map's side
  panel and in map `HELP`. `[1H]` read as "highlighted"; H is REPAIR. Its
  numbers come from the rule set's tuning, so the key follows a balance
  change.

## A Godot frontend (2026-11-28, the maintainer's decision)

The maintainer asked for SwiftGodot after the first playtest, ahead of the
brief's "no Godot until the MVP is playtested". The terminal stays the
reference frontend; the Godot one is a sketch of the two Slay the Spire
modes, a map and a battle.

- **Its own package, `godot/extension`.** It depends on SwiftGodot and on
  the main package's new `CarrierEngine` library product (CarrierCore,
  CarrierGen, CarrierContent). The main package never builds SwiftGodot, so
  `swift test` stays fast.
- **SwiftGodot 0.99.2, so macOS 14 and later.** The first attempt patched
  SwiftGodot's declared floor down to macOS 13 for the maintainer's Mac,
  but CI showed why the floor is 14: its signal types
  (`SignalWithArguments`, used by 258 generated signals) and its macro
  support use parameter packs in generic types, which need the Swift
  runtime that ships with macOS 14. No back-deployment exists. The last
  SwiftGodot without them (0.21) is for Godot 4.1 and predates Swift 6.
  `godot/scripts/fetch-swiftgodot.sh` pins the commit unpatched, and CI
  checks that both Mac slices say `minos 14.0`.
- **Godot 4.7.1 with the Compatibility renderer**, which Godot supports on
  Intel Macs from macOS 11.
- **The screens are built in Swift code**, not in scenes: `main.tscn` has
  one node, `NoCarrierGame`, which redraws the screen for the contract's
  phase from the state after each action. No GDScript.
- **Map:** the nodes on their grid with their links; a bright border marks
  a node you can attack, amber marks the sysop's; click to attack (or scan
  an unscanned node, or reinforce a contested one); hover for the details;
  the sysop's next move, the map key and the deck beside; WAIT and JACK OUT.
- **Battle:** your rig on the left (Integrity, Proxy, cycles as pips, RAM,
  daemons), the ICE in the middle with each one's next move over it, the
  machine's layers on the right; the hand as cards along the bottom with
  every ability in words and a refusal (`NO CYC`) on a card that cannot
  run; END TURN and LOGOUT. GHOST or CLAIM, the loot, a DATA upgrade and
  the end of the contract are dialogs over the screen.
- **Content is read from the project** (`res://content/`, a copy made by
  the build) through the new `ContentLoader.load(source:read:)`, because
  `Bundle.module` cannot find a bundle from inside Godot.
- **Not yet:** choosing the objective (it is always TAKEOVER), deleting a
  card for loot when Storage is full, the `RejectReason` text for a refused
  map action (it shows in the log), animation, sound.
- **Known issue:** Godot's first import of a fresh project with the
  extension crashes as Godot quits (a SIGSEGV inside Godot during
  shutdown). The import itself completes, and every later run is clean. The
  Mac download ships an imported project so a playtester does not hit it.

## M7 plan — One trigger system for every source (2026-11-28)

Refines Addendum 01 §4 and §8 ("a small enum of hooks") and the kickoff's
firmware chips (§5). This is a plan for M7, not built yet. The idea comes
from Slay the Spire 2, where every game object can react to every trigger
and most reactions are empty.

- **The problem.** Each trigger point today is a separate field and a
  separate loop: `DaemonSpec.onTurnStart` (looped in `startTurn`),
  `CardDefinition.endOfTurnInHand` (looped in `endTurn`), `DaemonSpec.passives`
  (summed by `reduce` in `FightResolver`), and GHOST.DMN's `quietFirstCard`,
  which the contract reads. M7's modifiers would add a third shape
  (`onTick`, `onCapture`, `onAlertStateChange`). Relics, boons, implants and
  environmental effects would add more.
- **One closed `Trigger` enum** for both levels. Fight: turn start, turn
  end, card played, damage dealt, layer broken, ICE attacks. Contract:
  tick, node captured, node accessed, Alert state changed, fight started,
  fight ended. A first list; a trigger joins when a piece of content needs
  it.
- **Two shapes of hook.** A *reaction* (`trigger` plus a list of effects)
  runs effects when the trigger fires. A *modifier* answers a question that
  the engine asks (exploit damage, ICE Trace, a card's Noise, Alert gain) and
  returns a change in integers or percents. `Passive` becomes the modifier
  shape, open to every source and not only daemons. Arbitrary scripting is
  still out.
- **Every source carries hooks the same way**, as data in JSON. Hooks are a
  sorted array, never a dictionary. The sources:
  - *Environment:* contract modifiers (NIGHT SHIFT, HONEYPOT, FIBER
    BACKBONE), and later conditions on a node or a machine (an OS family's
    quirk, an implanted node).
  - *Hardware (relics):* permanent, on the rig, for the whole run (kickoff
    §5's firmware chips).
  - *Boons:* temporary only, with a duration, from the BBS or an event (M8
    or later). The other side of a boon (a curse, Heat) uses the same shape.
  - *Daemons*, *ICE*, and *cards in hand* (malware).
- **A fixed firing order:** environment, hardware, boons, daemons in start
  order, ICE in slot order, cards in hand in hand order. The golden
  transcripts pin it. A first guess: the rules of the world go first, then
  the player's, then the opponent's.
- **Re-entry.** A trigger that fires while a hook's effects run waits in a
  first-in, first-out queue and fires after them. A depth cap in
  `tuning.json` (read from `state.rules.tuning`) stops a loop and emits
  an event.
- **Fight effects and contract effects stay apart.** `Effect` speaks about
  a fight (layers, Proxy, cycles). Contract hooks need their own small enum
  (Alert, Trace, reveal a node, access a node). One enum that holds both
  would let a card name an effect that means nothing in a fight.
- **In Swift**, a `TriggerSource` protocol in `CarrierCore`, with
  `reactions(to:)` and `modifiers(for:)` declared in the protocol body and
  extension defaults that return nothing. `CardDefinition`,
  `ICEDefinition`, the modifier, hardware and boon types conform. A method
  that exists only in the extension would be dispatched statically, and a
  conforming type's own version would be skipped silently.
- **The M7 order of work.** First move daemons, malware and passives onto
  the trigger system, keeping `daemonTriggered` and `malwareTriggered`, and
  show that every golden transcript stays unchanged. That proves the
  refactor. Then build GHOST CLAUSE, HONEYPOT, NIGHT SHIFT and INSIDER as
  environment sources. The framework is not a mechanic, so it needs no flag
  of its own. Each modifier is a `contract` flag, off by default.
- **Not in M7:** relic hardware and boons themselves (they need runs,
  M8), and node or machine conditions. M7 only has to show that a new kind
  of source is one new conforming type and its JSON, with no change to the
  engine.
- **Relics are hardware** (the maintainer's decision). A permanent boon is
  a hardware upgrade on the rig, as in Slay the Spire, where relics last the
  run. Hardware comes in two kinds:
  - *stat upgrades*, which exist now: the DATA node rewards (+1 CPU, +2 RAM,
    +4 Storage, +10 max Integrity);
  - *relic hardware*: a part with hooks, for example a MATH COPROCESSOR
    (the first exploit each fight deals more) or a SURGE PROTECTOR
    (Integrity stops at 1 once per contract).

  Both are hardware sources. A stat upgrade is a source that has a modifier
  and no reaction. "Boon" now means only something temporary.
- **No cap on hardware for now** (the maintainer's decision). Parts pile up
  over a run, as relics do. If the sim shows stacking running away, the
  fallback is expansion slots from the Chassis, where a full rig means
  pulling one part to fit another.
- **Open for the maintainer:** does a boon last a number of contracts, a
  number of ticks, or until it is used? Can ICE hold reactions (an ICE that
  hits back when you play an exploit), or only intents?

## Addendum 03 — Cracking codes (2026-11-28, the maintainer's direction)

The maintainer asked to replace the card fight with a Mastermind-style code
puzzle (`docs/design/addendum-03-code-cracking.md`): symbols, abstract but
English-looking; Mastermind counts for feedback for now.

- **A separate prototype first: `carrier crack`.** One lock, no map, no
  rewards, to find out whether it is fun before anything else changes. The
  fight, the contract, the golden transcripts and the rule set are
  untouched.
- **Its own content file, `crack.json`**, read into `ContentPack.crack`.
  `CrackEngine` reads the numbers from it directly, not from the rule set:
  there are no rule layers to compose yet. When the crack joins contracts,
  it goes behind a flag and its numbers move under `RuleSet`.
- **The symbols are `A E K R X Z`**: letters, easy to tell apart, none of
  them a word. A glyph is one line of `crack.json`.
- **A symbol appears at most twice in a code** (`maxRepeats`), because the
  starter deck has two of each. A code with three As would be impossible to
  enter.
- **Empty slots may be guessed** and match nothing. With 3 energy and 4
  slots, the first guess could not fill the board otherwise.
- **The hand is kept and refilled to 5** (the maintainer's idea from the
  deck talk), and a placed card stays on the board until replaced.
- **DROP** sends a hand card to the discard pile for 1 energy, so a hand of
  useless symbols cannot lock the player out.
- **Not yet:** replays (`--record`), the MCP tools, the Godot screen.

### Crack tuning, DIAL and PROBE (2026-11-28)

The maintainer asked for difficulty tuning first, and for cards that reveal
a slot or change their symbol in place.

- **PROBE** reveals one slot's symbol (`revealed` in the state, a `KNOWN`
  line on screen). **DIAL** sits on the board and turns to another symbol
  for 1 energy a step, the short way round the symbol list. Both are
  `kind`s of crack card in `crack.json`; a card without a `kind` is a
  symbol card.
- **One verb for cards:** `.play(handIndex:slot:)` (typed `1 3`) places a
  symbol or dial card and probes with a probe, so the player learns one
  command.
- **A dial goes back to its printed symbol** when it leaves the board.
- **A probe on a slot already known is refused**, so it cannot waste energy.
- **`crack.json` gained required `turn` and `probe` costs.** A content
  directory copied before them must add both; no number defaults in Swift.
- **`carrier crack --sim N`** plays N cracks with `CrackBot`
  (`CarrierSim`). The sweep is in `docs/playtest/2026-11-28-crack-tuning.md`.
- **New default: 7 guesses (alarm +15), and the starter deck gains 1 DIAL
  and 1 PROBE.** The bot wins 89%. The old default (10 guesses, no special
  cards) was 98%.
- **Harder servers should lengthen the code before adding symbols:** a fifth
  slot costs the bot 6 points, two more symbols 61.

### Three servers (2026-11-28)

The maintainer asked how servers can feel different, and chose a
three-server prototype (addendum 03, §6).

- **The lock settings moved from the top of `crack.json` into `servers`:**
  symbols, code length, repeats, alarm a guess, escalation, feedback style
  and interference. The rig, the cards and the alarm's maximum stay shared.
  A content directory from before this change must be rewritten.
- **KIOSK TERMINAL is the default server** (the first in the list), so a
  first crack is the gentlest.
- **Feedback styles:** `counts`, `hits`, `slots`. Slot marks give hits
  first, then nears left to right, so the near marks add up to the
  Mastermind count.
- **Interference acts at the end of a turn, after the guess,** on every turn
  divisible by its `every`. SCRAMBLE draws its two slots from the crack's
  PRNG. ROTATE records the guess count in `rotations`, so a solver can read
  old feedback against the code as it was.
- **`CrackEngine.start` takes the server** as an argument; no server is
  defaulted in Swift, which would put lock numbers in code.
- **`carrier crack --sim N` with no `--server` runs every server.**
- **Tuned by bot:** KIOSK 98%, CORPORATE 92%, ROOT 69%. The bot tracks
  ROTATE exactly, so ROOT is probably harder for a person than that.

### The reward run and HOLD (2026-11-28)

The maintainer asked for a run with rewards that force hard choices, and
for HOLD (addendum 03, §7).

- **`carrier crack` plays a run** (`run.servers` in `crack.json`); `--server`
  plays one crack, as a run of one, so one session type serves both.
- **`CrackRunEngine`** is a pure reducer around `CrackEngine`. Crack `n`
  uses `Seed.derive(seed, "run/crack/n")`, its reward
  `Seed.derive(seed, "run/reward/n")`.
- **A reward is take one of 3, remove one, or skip.** The deck limit (15)
  makes the first take fill the deck. A deck never shrinks below hand size
  + the next code's length.
- **HOLD** ends a turn with no guess for `alarm.hold` (4). The server still
  acts.
- **Seven card kinds:** SNIFF, COUNT, LOCK (on a full slot), DEBUG, SPOOF,
  SHIFT, OVERCLOCK (alone, typed as the bare card number). A card's
  `cost`, `amount` and `penalty` are in `crack.json`; its rules text is
  built from them (`CrackCard.rules`).
- **Utility cards cost 0 energy.** At 1 or 2 they lost the bot games on
  every server; energy is the crack's bottleneck.
- **DEBUG has no alarm surcharge** and OVERCLOCK no penalty, for now: with
  them, both were losses.
- **Each guess records the style it was answered in**, so a solver reads a
  DEBUG guess as per-slot marks.
- **A ROTATE can now come before the first guess or between guesses** (after
  a HOLD); the bot applies rotations by the guess count stamped on each.
  The bot test that it never rules out the real code caught this.
- **The bot's baselines moved** with HOLD: KIOSK 100%, CORPORATE 94%, ROOT
  70%.
- **No mechanic flags yet.** HOLD, the card kinds and the run live only in
  the standalone `carrier crack` prototype, outside `RuleSet`, so no
  existing game changes. Each gets a flag when the crack joins contracts.
- **A HOLD keeps an armed DEBUG or SPOOF** for the next real guess.
- **Not yet:** a duplicate upgrading a card, a bot that plays whole runs
  (it does not choose rewards), the Godot and MCP frontends.

### Card text in ten words (2026-11-28, the maintainer's rule)

- **Every crack card explains itself in ten words or fewer.**
  `CrackCard.rules` builds the text from the card's kind and numbers;
  `CrackCard.maxRuleWords` is the limit and a test checks every bundled
  card and the longest numbers a card could have.
- **THIS SLOT in the text means the card is played on a slot**; any other
  card is played on its own. The text teaches the command.
- **The reward screen shows each card's energy cost** beside its text: cost
  was the largest factor in a card's worth in the sim.

### Keywords in bold (2026-11-28, the maintainer's rule)

- **Card text shows its keywords in bold; each keyword has an explanation
  a player can call up.** On a frontend with a mouse, hovering a keyword
  shows it; in the terminal, `? WORD` (or `DEFINE WORD`) prints it.
- **The keywords and their explanations are content**: `keywords` in
  `crack.json`, each one upper-case word explained in ten words or fewer
  (validated). Now: CODE, SLOT, BOARD, GUESS, ALARM, ENERGY, SCRAMBLE,
  ROTATE.
- **Which words are bold is derived from the text**
  (`CrackContent.spans`), so a card's bold words always match its rules.
  Punctuation, a possessive `'S` and a plural `S` still find the keyword.
- **Only card text is bold**, as in the reward offers and `INFO`. Game log
  lines such as "E TO SLOT 3" stay plain.
- **The terminal bolds with ANSI bold;** piped output and `--plain` show
  plain text.
- **Not yet: the hover.** The crack has no Godot screen. `CrackTextSpan`
  is what a Godot card would render, a bold run with a tooltip per
  keyword.

### The crack in Godot (2026-11-28, the maintainer's decision)

"Make the UI for code crack: that's our concept." The Godot frontend now
opens on the crack run.

- **Crack is Godot's default mode;** `--mode contract` shows the map and
  the battle. The smoke test checks both.
- **Click a card, then a slot,** to play a card on a slot; a card ON ITS
  OWN runs on the click. Click two slots to swap. A dial has `<` `>` to turn
  one step. DROP CARD drops the picked card. The selection lives in
  `CrackPlay`, the frontend's holder, and never reaches the engine.
- **Keywords are bold and bright in card text, with the meaning on hover**
  (a BBCode `hint`, quoted so an apostrophe in the meaning is safe). The
  text comes from `CrackContent.spans`, as in the terminal.
- **The reward is a dialog over the board:** three offers as cards, the next
  server's profile, the deck as buttons to remove one, and SKIP.
- **New components:** `CrackCardView`, `SlotView`, `GuessList`,
  `RuleText`; screens `CrackView` and `CrackOverlay`; gallery sheets
  `crack-cards`, `crack-slots`, `crack-guesses`.
- **`--hover X,Y`** moves the mouse for a tooltip screenshot.

### Animation for tension (2026-11-28, the maintainer's direction)

"Every choice and every placement matters. It needs to feel that way too."
The Godot crack now animates each action's events (`CrackAnimator`).

- **A guess is revealed slot by slot** (0.34 s a slot): the tile flashes as
  the server reads it and the mark lands in the guess list; a 0.5 s pause;
  then the counts, or NOTHING. The alarm bar then climbs, the screen
  flashes red and shakes, harder the fuller the alarm. The new hand comes
  after.
- **Clicks wait while an animation plays,** so the verdict cannot be
  skipped.
- **Pressure between actions:** from 60% alarm the bar pulses, faster from
  80%, where a red frame breathes round the screen and TRACE IMMINENT
  blinks. A guess that would fill the alarm turns the GUESS button red with
  LAST CHANCE (`CrackEngine.guessTraces`, so the frontend restates no
  rule).
- **The server's moves are banners:** SCRAMBLE jolts the two slots it swaps,
  CODE ROTATED blinks what the probes found. Placing a card pops its tile;
  a probe's answer blinks in.
- **Endings:** a winning guess fills the bar quietly, then the board lights
  up in a wave with ACCESS GRANTED; a traced line floods red, shakes hard,
  and shows NO CARRIER. The reward or the end dialog follows.
- **How:** the screen is still redrawn from the state after each action;
  the animation starts from the new screen and works backwards from the
  events (it hides the last guess's marks and puts the alarm bar back, then
  replays them). Every tween is created on the node it moves, so a redraw
  stops it.
- **Recording:** `--live card:1,slot:0,guess` plays clicks one at a time
  with the animations, then quits; with Godot's `--write-movie` and
  `--fixed-fps 30` it records a crack frame by frame.
- **No sound yet** (CLAUDE.md, "What Not To Do"). The timeline has the beats
  a soundtrack would follow: a tick per slot, the pause, the verdict, the
  alarm's pulse.

## Addendum 04 — The breach (2026-11-28, the maintainer's direction)

After the code puzzle, the maintainer asked for cards that are programs
rather than values, a server whose defences come from what it is, a
password won rather than guessed, and a choice of when to stop
(`docs/design/addendum-04-breach.md`).

- **A new prototype, `carrier breach`, beside `carrier crack`.** Its own
  engine (`BreachEngine`), content (`breach.json`, read into
  `ContentPack.breach`), bot (`BreachBot`) and sim.
- **The Godot frontend opens on the breach;** `--mode crack` and
  `--mode contract` show the others. The smoke test checks all three.
- **The haul is lost on a trace; RECON banks on reaching a foothold.** The
  maintainer had not answered either question; these were the defaults
  proposed, and each is one line of `breach.json` (`banked`).
- **A hidden property is a gamble, not a refusal:** a program that depends
  on one can run; if the property is against it, it fails, costs its
  energy and noise, and the property becomes known.
- **Wrong system is refused before missing access,** because it says the
  program can never work here.
- **Reaching a new depth escalates the sysop's plan** to a move that depth
  woke, but its clock keeps running: going deeper never dodges a move that
  is due. Its plan is always shown, with when it comes.
- **A patch reveals nothing:** the player learns the kernel was patched only
  if they already knew it was old.
- **Tuned by sim** (addendum 04, §8): loud 7 alarm a point, TRACES +15,
  the sysop acting every turn on corporate and root and every 2 on a kiosk.
- **The crack's animation pieces are shared:** the breach uses the same
  stage, banners, alarm climb, trace and pressure (`CrackAnimator`).
- **Not yet:** a run of breaches with rewards, keyword tooltips on breach
  cards, the MCP tools.

## Addendum 04 v2 — Tools per stage (2026-11-29, the maintainer's direction)

The maintainer asked that different tools help at different stages, that
different approaches succeed in different ways, and that some depend on
owned neighbours (addendum 04, §5 and §6).

- **CREDENTIALS is a password meter** sized by the hidden policy (weak 6,
  strong 18), chipped by programs; PHISH and PASSWORD REUSE skip it.
- **SHELL is a combo:** OVERFLOW sets up, PAYLOAD pays off in the same turn.
- **ROOT comes from properties, trust or waiting.** SHADOW DUMP, PASS THE
  HASH and REMOTE LOGIN are gone.
- **Daemons stay in RAM** (2 slots, `ram`), not in the discard.
- **Owned neighbours are a number per server** (the role's range, or
  `--owned`), not a network map. The maintainer said yes to "owned
  neighbours"; the number was the proposal's lighter option.
- **The approach decides the aftermath** (quiet under 35 alarm, loud at 70,
  social): the overlay says it; nothing reads it until runs.
- **ROTATES PASSWORDS refills the meter.** Without it, any chip re-cracked
  the password at once.
- **Jacking out keeps a banked prize** even after the access is lost.

## The two rigs (2026-11-29, the maintainer's answers)

Addendum 04, §12.

- **One rig, and it is the player's relic bar.** The breach shows it from
  `breach.json` (`rig`). When the fight and the breach merge, they read the
  same rig; the fight's `tuning.json` rig waits for that.
- **A rig part shows a number the rules already use.** The starting rig
  gives today's numbers, so nothing plays differently.
- **Loudness stays on programs.** The modem shows no number.
- **A server's hardware explains and changes no rule yet** (the
  maintainer: "explain for now"). Making it change a rule would be a
  flagged mechanic.
- **The server reveals itself with depth** (`serverRig.reveal`), and stays
  revealed when access is lost (`BreachState.deepest`). The engine sends
  `specsLearned` so a frontend can show the new lines.
- **The server's hardware draws from `Seed.derive(seed, "rig")`,** passed in
  by the frontend (`BreachRigGenerator` in `CarrierGen`), because
  `CarrierCore` cannot read the org and OS tables of the contract content.

## Sound and music (2026-11-29, the maintainer's answers)

- **The rule against sound before the MVP playtest is lifted,** and so is
  the one against a CRT shader (the scan-line overlay). Steam still waits.
- **A full game soundtrack, everywhere:** the breach, the crack, the map
  and the fight, and the menus.
- **More ambient than clubby,** with room to lift the tempo as the alarm
  rises.
- **The music follows the player's rig, not each server,** so a run keeps
  one sound until the rig changes. It may become a fixed set of tracks
  later rather than strictly procedural.
- **The music never draws from the game's PRNG** and no rule reads it.

## The breach screen comes alive (2026-11-29, the maintainer's direction)

"Let's start fine-tuning the visual. I want this to feel more retro without
degrading the graphics. Can we simulate scan lines, and have more activity
on the screen? ... Players should feel that when they play a card they also
feel powerful, enabled, agentic." All of it is in the Godot frontend; no
rule, tuning number or event changed.

- **A light CRT overlay** (the rule against it is lifted; see "Sound and
  music" above):
  `godot/project/shaders/crt.gdshader` on a canvas layer over every screen
  (`CRTOverlay`). One-pixel scan lines every third physical row (14% darker),
  a faint glow round bright pixels, a slow roll bar off screen part of the
  time, a soft edge. No blur, no curvature, no noise: text stays sharp at
  1440x900. `--no-crt` turns it off; the component gallery never has it.
  Steam still waits.
- **Ambient activity round the breach** (`AmbientFeed`, `AmbientText`,
  `AmbientView`): the player's terminal scrolls code (hex dumps, disassembly,
  shell commands), the server's syslog scrolls its daemons, and a NET panel
  shows packets each way, a load sparkline, byte counts, a hex stream and the
  open ports. It names only what the player knows (the OS, the known
  services and hash), never a hidden property. Events put their own lines
  in: the program just run, what it gained, the password rounds, the sysop's
  commands in red. It quickens as the alarm climbs.
- **Ambient text is deterministic.** It draws from its own
  `Xoshiro256StarStar`, seeded with `Seed.derive(seed, "ambient")`, and moves
  with the frame's delta, so a Movie Maker recording (fixed frame rate) of
  the same seed and inputs is the same. Godot's `randf` and the system RNG
  are never used. It lives in `NoCarrierGame` across redraws and binds to
  each new screen's labels.
- **Each program has its own traffic on the NET panel** (`NetScript`,
  the maintainer's decision, 2026-11-29). A breach card names a `net`
  pattern in `breach.json`: `scan` (probes go out one by one and the open
  ports fill in), `flood` (the wire packed with login guesses), `handshake`
  (SYN, SYN ACK, ACK, then a session on the card's port, lit), `download`
  (a wave back and a percentage), `inject` (a NOP sled and a return
  address), `sniff` (captured keystrokes, one at a time), `quiet` (one
  packet, then a still wire) and `pivot` (the target moves to an owned
  host). Louder cards play longer, busier scripts. A card that fails is cut
  short by a red reset. It is flavour: no rule reads `net`, so it needs no
  mechanic flag, and its lengths and timings stay in Swift with the rest of
  the animation, and a new pattern is a new `BreachNetPattern` case and its
  script. `--mode breach --gallery net` shows them all, live.
- **Cards hit** (`CardFX`, `BreachTimeline`). Under the mouse a card lifts
  18 px and glows. Played, a copy of it winds up (0.07 s), snaps to what it
  hit (0.17 s): the access chip it gained, the password meter, RAM, the
  server panel for what it found or failed on, the discard for a drop. The
  hit is a ring, a burst of code scraps, a flash in the hit's color, a screen
  kick in proportion to the card (cost, noise, what it got), and a 0.07 s
  hit-stop (the card hangs on its target, white-hot, before the hit goes
  off; a tween, not `Engine.timeScale`, so nothing else stalls). The result lands at once as a pop where it
  happened (`+FOOTHOLD`, `-3`), instead of a banner that holds the screen:
  the core hit is under 0.4 s. Depth, password cracked and the sysop keep
  their banners.
- **A refused card shakes and says why above itself,** at once, and blocks
  nothing.
- **The top corners stay free** for the rig panels (the player's and the
  server's): the feeds sit lower, under the server's panels on the left and
  below a reserved gap on the right.


## The soundtrack, as built (2026-11-29)

How the music in the Godot frontend works. Sketches and the first listening
clips came before it; this is the first version in the game.

- **Two halves.** `CarrierMusic` (main package, in the `CarrierEngine`
  product) is pure and integer-only, like the rules: it composes a
  `MusicScore` from a seed and reads a `MusicMood` (stress 0 to 100, depth
  0 to 3, a blow coming, the scene) and `MusicCue`s from each mode's state
  and events. The synth is in `godot/extension/.../Audio/`: Swift voices
  (PolyBLEP saws and squares, a state-variable filter, envelopes) fill two
  `AudioStreamGenerator`s from `_process`, and Godot's own delay, reverb
  and hard limiter on the `Music` and `MusicSpace` buses do the rest.
  The limiter's pre-gain (+3 dB) lifts the mix and its ceiling (-1 dB) is
  the last word: Godot applies a bus's volume after its effects, so a bus
  volume would push limited peaks back over 0 dB (it did, in the loud demo).
  `scripts/check-core-purity.sh` covers `CarrierMusic`.
- **The seed is the rig.** `MusicSeed.rig` hashes the breach rig's part
  slots and names (`breach.json`, `rig.parts`); the composer draws from its
  own `Xoshiro256StarStar` on `Seed.derive(seed, "music")`. Same rig, same
  track; the game's PRNG is never touched. A snapshot pins the bundled
  rig's track.
- **A track is data.** `MusicScore` is `Codable`, and `music.json` has a
  `tracks` list. When it holds any, the seed picks one of them instead of
  composing, so a fixed set of authored tracks needs no change to the
  synth.
- **`music.json` holds every choice and every curve:** the roots, modes and
  chord loops a seed can pick, the tempo range and how much stress lifts it
  (40% at full stress then; 20% now), and where each part comes in. The sound itself
  (envelopes, levels, filter shapes) is in the synth, as the animation
  timings are in the animators. `ContentPack.validate()` checks the file.
- **Ambient first** (since retuned; see "A Tron-style soundtrack" below). Depth 0 is a drone and a pad (a chord every two bars,
  slow attack). Depth 1 adds an arpeggio in 8ths and soft ticks; depth 2 a
  bass pulse and sparse hats; depth 3 a heartbeat kick. Stress drives the
  rest: from 50 a chord every bar, from 55 a bass in 16ths and the
  arpeggio in 16ths, from 60 a half-time snare, from 70 the tonic and
  flat-two loop and the alarm's pulse, from 78 four on the floor. Glitches
  (modem chirps, stutters, crushes) start above 30.
- **Each mode's mood.** The breach: alarm, access depth, and a sysop move
  due after this turn that would hurt (it takes access the player holds,
  patches the server, or pushes the alarm past 70); a corporate sysop
  acts every turn, so a riser on every move would mean nothing. The crack: alarm, servers cracked plus the first
  guess, one HOLD from the trace. The contract map: the trace or the alert,
  the share of the network held. The fight: the trace or lost integrity,
  layers breached. Rewards and upgrades are calm.
- **Cues land one a 16th,** in the order of the action's events, so a
  batch follows the screen as it plays the events out.
- **Endings.** Root (and a won run or contract): the arrangement clears
  and a major-seventh chord opens. Traced: the tape stops, line noise, the
  2100 Hz carrier tone, silence, then the drone returns. Jacked out: a fade
  and a hang-up click.
- **Options.** `--no-music` on the Godot command line; M mutes in play. No
  environment variable.
- **Cost.** About 3% of one core in an optimized build (95 s of the
  busiest arrangement render in 3 s). Play and record from
  `godot/scripts/build.sh release`.

## Making card impact visible (2026-11-29)

The maintainer found that cards did not seem to change the machine: only
the access level moved. Every exploit but one was `damage N` on an HP bar,
and the machine's users, files and OS never showed in a fight. This pass
shows the machine, and adds three experiments that give cards something on
it to change. Each is a first guess for the playtest.

**Always on (presentation; no event or rule changes, so the golden
transcripts do not change). With every flag off, ports, accounts and files
are only words derived from the state, so they need no event:**

- **Each layer says what its HP stands for.** `FightState.readout(of:)`
  (CarrierCore, so every frontend says the same): FIREWALL shows
  `FILTERED`, then `OPEN 79,21` as damage opens the OS family's services,
  then `DOWN`; AUTH shows the family's prompt (`LOGIN:`), then
  `USER <name>` from the machine's users, then its superuser (`ROOT`);
  KERNEL shows three words: intact, damaged, breached. Services and users
  open in proportion to damage, rounded down (`FightState.share`). The
  words live in a new optional `terminal` object per OS family in
  `os_families.json`, which `validate()` checks.
- **Each card prints a flavor line** when it runs (`flavor` in
  `cards.json`, with `{user}` and `{host}` filled from the machine). The
  terminal prints it under the card's own line.
- **The hand previews each card**: `3 BRUTE.EXE 1 FW 10>4 ATK 6`.
  `Engine.preview(playing:in:)` plays the card on a copy of the state, so
  the preview includes carry-over and every bonus. Before PROBE the copy
  has no weak or resist tags, so the preview gives nothing away; after it,
  the preview matches the rules exactly. MCP shows it as `would_do`.
- **Files come into view**: the system files when FIREWALL falls, a user's
  home when the player holds that account, everything when AUTH falls. The
  log names new ones (`NEW FILES:`), and a new `LS` command lists them.
- **The log says what changed** after each action (`PORT 21 FTP OPEN`,
  `AUTH: USER billing`), from `FightNarration.changes`, which compares the
  states before and after.
- **A card's words follow the rules.** `CardDefinition.under(_:)` drops
  the effects of a flag that is off, so with the experiments off OVERFLOW
  still reads `ATK 5`. The terminal, MCP and Godot show cards through it.

**Experiments (category `experiment`, off by default, `--flag name=on`;
`carrier fight` now takes `--flag` too):**

- **`machineStatus` (B.5).** A new `status` effect leaves a named status
  on the machine, shown on a `STATUS:` line. It carries a daemon passive
  and lasts `until` the next exploit, the next turn, or the fight. A
  status set again replaces the old one. OVERFLOW and STACK SMASH leave
  CORE DUMP (exploits +3, until your next exploit); FORKBOMB leaves
  LOAD 99% (ICE TRACE -2, until your next turn). Lives in
  `FightResolver+Play.swift` and `FightResolver.passives`.
- **`accounts` (B.6).** A new `takeAccount` effect takes the next user the
  player does not hold, while AUTH stands. Each account held adds
  `accounts.authBonus` (2) to each exploit hit on AUTH. PHISH and
  DICTIONARY take accounts. With the flag on, AUTH shows the accounts
  taken instead of the share by damage. Lives in `FightResolver+Damage.swift`.
- **`services` (B.7).** A card with `needsOpenPort` (OVERFLOW, STACK
  SMASH, INJECT) is refused (`NO PORT`) while FIREWALL is the current layer
  and no service is open yet. A machine whose family lists no services has
  no port to wait for. With the flag on, an open port is a rule, so a port
  that damage opens or HARDEN closes is an event (`portOpened`,
  `portClosed`); off, the log's derived line says it instead. For now this
  is only a restriction; the playtest should say whether it needs a reward
  too. Lives in `FightResolver+Play.swift` and `FightResolver+Damage.swift`.

**Fixed on the way:** the interactive screen did not erase the rest of a
row, so in the 80-column layout a shorter panel line left the end of the
longer one behind it. `Phosphor.screen` now erases to the end of each line.

**Not done:** C.8 (ICE intents in machine terms). The Godot battle screen
does not show the readouts, the STATUS line or the preview yet; it only
shows cards under the rules.


## Cards that move (2026-11-29, the maintainer's direction)

"Let's work on animations around drawing, playing, and discarding cards --
I want them to feel more fluid, think of StS or Hearthstone or MtG." All of
it is in the Godot frontend; no rule, tuning number or event changed.

- **One hand layer for the breach and the battle** (`HandLayer`). The
  screens are rebuilt after every action, so a card in a row of controls
  cannot move from one screen to the next. The screens now leave the hand
  and the two piles as empty places (`HandLayer.Anchors`), and a layer that
  outlives each redraw draws the cards over them. It reads the state
  (`HandLayer.Deck`, by card `uid`) and never changes it. The crack keeps
  its own hand: its cards go into slots, not at a target. So the crack's
  piles stay `PileView` (a name and a count); the layer's piles are
  `PileCounter`, a card back whose count moves with the cards in flight.
- **The hand is one level row** (the maintainer, after the first video:
  tilted cards do not suit the screen; everything stays aligned). No card
  ever turns, in the hand or in flight. Each card eases to its place every
  frame, so a hand that grows or shrinks closes up smoothly. Under the
  mouse a card rises whole, grows 12% and its neighbours make room. The
  layer hit-tests the cards itself, the hovered card first, so the hover
  never flickers.
- **Drag to play, or click.** A card follows the mouse, level; let go above
  the hand and it runs, below and it goes back. A click still runs it.
- **Draw.** Each card leaves the draw pile small, arcs up and lands in its
  place with a little overshoot, 0.085 s apart; the fan opens for it as it
  leaves the pile. The pile counts change as each card leaves or lands, and
  the number jumps.
- **Play.** In the breach the card itself (no longer a copy) winds up, snaps
  at what it hits and hangs there white-hot (`CardFX` keeps the timings, the
  ring, the burst, the flash and the kick), then lingers on its target for
  0.55 s while the hit plays out (the maintainer asked for longer); then it
  goes on to the discard pile, or into RAM if it is a daemon. In the battle
  a played card shows on the stage above the hand for 0.45 s, then goes to
  its pile; an exhausted or used-up card burns out where it is.
- **Discard and reshuffle.** At the end of a battle turn the hand goes to
  the discard pile from the right, one by one. A reshuffle sends card backs
  from the discard pile to the draw pile before the draw. The engine's
  events (`handDiscarded`, `deckReshuffled`, the breach's `reshuffled`) say
  what the state alone cannot: the same card can be discarded, reshuffled
  and drawn again in one action.
- **The breach's timeline cues the hand.** The draw waits for the `drew`
  beat (after the sysop and the new turn's banner), and the strike for the
  timeline's start, so the cards move in step with the rest of the screen.
  A card still waiting after 8 s goes anyway.
- **A refused card** shakes and flushes red where it is, and the breach
  still says why above it.
- **Testing.** `--press`, `--move` and `--release X,Y` script a drag beside
  `--click`; the clicks and the screenshot wait for the cards to land.
- **Every number is a first guess** (`HandLayer.Timing`, `HandLayer.Fan`).
  The playtest questions: does the draw feel quick enough at the start of
  each turn, is drag-to-play wanted, and does the linger slow play down?


## The breach: a whole new hand each turn, and a run (2026-11-29, the maintainer's direction)

"Players should cycle through the deck faster: they should discard their
whole hand after each turn. The starting deck has too many different
cards. We want to start simple and let the player control the direction
and complexity of their deck." The maintainer chose, from the proposals:
remove DROP, and a small generic deck with a pick after each breach.

- **END TURN discards the whole hand** (`BreachEngine.endTurn`, event
  `handDiscarded`), then the daemons run, the sysop acts and a new hand of
  5 is drawn. A 10-card deck reshuffles every second turn. This changes the
  breach's rule outright, without a flag: the breach has no `RuleSet`
  (its numbers are all in `breach.json`), and it has no golden transcript.
- **DROP is gone** (the action, `dropCost`, the button): the end of the
  turn clears dead cards. The DISK rig part no
  longer stands for a number.
- **The starter deck is 10 cards of 5 kinds, all generic**: PORT KNOCK x2,
  BRUTE FORCE x3, OVERFLOW x2, PAYLOAD x2, WAIT FOR ADMIN. None needs a
  service, an OS, a hidden property or an owned neighbour, so it can reach
  ROOT anywhere, slowly. **PORT KNOCK** is new: a foothold on any server,
  cost 2, loud 2, where the service footholds cost 1. A test pins that the
  starter needs nothing of the server.
- **A run** (`breach.json`, `run`): a kiosk, then a corporate host, then a
  sysop's root server. After a breach that was not traced, the player
  picks one of 3 programs from the pool (every other card) or skips; the
  offer draws from its own seed (`BreachEngine.rewardOffer`). A trace, or
  the last server, ends the run, and the next starts from the starter deck.
  The run is the Godot screen's (`BreachRun`); `carrier breach --sim` still
  plays single breaches. `--role` keeps every breach of a run on one role.
- **Why the run starts on a kiosk.** The sim (500 breaches, a bot that
  never stops, no rewards) roots 60% of kiosks with the new starter (68%
  with the old deck) but 4% of corporate hosts (26% with the old deck) and
  2% of root servers. The generic deck is slow by design; the picks are
  what should carry a run up the ladder. Untested: the bot takes no
  rewards, so the sim cannot yet say how a run fares.
- **Playtest questions:** is a corporate host winnable after one or two
  picks; is 1 of 3 the right offer; does PORT KNOCK cost too much?

## A Tron-style soundtrack (2026-11-29, the maintainer's direction)

"For the music, we need to be more Tron (like Disney's Daft Punk
soundtrack): a little more cyber, upbeat, electronic ... sometimes there's
a strong beat, sometimes it dies off for more ambience." This replaces
"more ambient than clubby" in "Sound and music" above. The style is the
reference, not the material: no melody, chord loop or sample from that
soundtrack.

- **Faster.** A calm track is 100 to 112 BPM (was 82 to 94), and full
  stress lifts it 20% (was 40%), so the top is about 134 rather than 132:
  the music starts upbeat instead of getting there.
- **The beat comes in earlier and drives sooner.** The bass pulse joins the
  arpeggio at depth 1, the kick at depth 2 (was 3). From stress 35 the
  bass rolls in 16ths and the kick is four on the floor (was 55 and 78);
  from 45 a snare backs it (was 60). Hats start denser (35% at no stress).
- **Phrases: the beat comes and goes** (`music.json`, `phrasing`;
  `MusicPhrasing.section` in CarrierMusic). Once the kick plays, each
  16-bar phrase grooves for 12 bars, then the drums, hats and bass stop
  for 4 while the arpeggio, pads and drone carry on. The last bar of that builds (a snare roll that thickens and
  rises, noise sweeping up), and the next phrase opens on a drop: a crash
  and a low brass swell. From stress 85 there are no breakdowns: a line
  that hot never rests.
- **The sidechain pump.** The pads, the drone, the bass, the arpeggio and
  the swell duck under each kick, deeper the harder it hits (at most 75%),
  and come back over about a beat. The drone also steps back (to 45%)
  while the drums play and swells back in a breakdown. In a breakdown
  there is no kick, so the pads open out, which is what makes the drop
  land. Measured offline on the bundled rig's track, the low end swings
  about twice as hard in a groove as before.
- The sound of each part (the swell's voicing, the pump's depth and
  recovery, the roll) is in the synth, as before; where each comes in is
  `music.json`.

## One frontend: Godot (2026-11-29, the maintainer's decision)

Two frontends caused confusion: a session showed the maintainer the
terminal game while every other session showed Godot. Godot is the only
frontend now.

- **Removed:** `CarrierTerminal` (the 40-column screens, the play, fight,
  crack and breach sessions, the parsers, `Phosphor`), `CarrierMCP` and
  `carrier mcp`, `carrier play` and `carrier fight`, the interactive halves
  of `carrier crack` and `carrier breach`, `.mcp.json`, the `macOS binary`
  workflow and the MCP playtest runbook. Their tests went with them.
- **Kept as dev tools in `carrier`:** `gen`, `sim`, `rules`, `replay` (now
  the event log from the engines, with no screen) and `crack --sim` /
  `breach --sim`.
- **Playtesting by Claude** uses the Godot frontend's own options instead
  of MCP: `--actions` and `--screenshot` for a contract,
  `--live` with `--write-movie` for a recording, under `xvfb-run` on
  Linux (`godot/README.md`).
- **The card-impact presentation** ("Making card impact visible") stays in
  CarrierCore (`FightState.readout`, `Engine.preview`, `FightNarration`,
  `CardDefinition.under`) for the Godot battle to use. Until it does, only
  `under` reaches the screen.

## The map is a planning desk (2026-11-29, the maintainer's direction)

The contract becomes the map half of the game, and the breach the other
half. The map must look and feel nothing like the breach, as a palette
cleanser. Of three mock-ups (a planning desk, a BBS in ANSI colour, a
telephone switchboard), the maintainer chose the desk.

- **The screen.** `DeskMapView` (in `godot/extension`) replaces the green
  map in every map phase: a dark wooden desk under a lamp. The subnet is a
  dot-matrix printout; the contract is a fax; an LED clock shows the tick
  (02:00 at tick 1, a quarter of an hour a tick, display only); a police
  scanner shows the Alert in ten lights; sticky notes hold trace,
  integrity, the deck size (hover it for the cards) and the sysop's next
  move; the printout's header carries the seed; a strip of printer paper
  holds the last log lines; paper tags are WAIT and JACK OUT.
- **Your notes are the state.** Ink and pencil on the printout come from
  what the player knows: "ours" on player nodes, SYSOP in marker on the
  sysop's, the ICE names under a scanned node, "?" on a detected one, a
  red "!" on a contested one, "way in" on an accessed one, the TARGET or
  (in a capture-ROOT contract) ROOT circled in red. A node the player can
  dial is inked heavier; the highlighter shows on hover. With fog, the
  printout starts nearly empty and fills in.
- **Its own look.** `Desk` holds the colours and the faces in
  `godot/project/fonts` (Caveat, OFL; Special Elite and Permanent Marker,
  Apache 2.0; licences beside them) and a system monospace for the
  printer (a Courier where the machine has one). The CRT
  overlay is hidden on the desk and comes back for the battle.
- **`--objective ID`** starts a Godot contract on any objective in
  `objectives.json` (it was always TAKEOVER).
- **Dropped from the old map:** the MAP KEY. A node's meaning is in its
  hover note instead, so the desk carries no legend.
- **The transition** (`DialTransition`). Dialling in: the desk zooms
  into the node clicked and goes dark, a modem dials on black phosphor
  (`ATDT 555-01NN`, `CARRIER <the machine's modem>`, `CONNECT <host>`; the
  number is decoration), and a CRT warms up, a bright line opening into
  the battle. Hanging up, when a fight ends: NO CARRIER over the battle,
  the monitor folds to a line and a dot, and the desk pulls back in from
  close up. Both take the clicks while they run, and hold `--live`.
  Contract mode takes `--live` too, so the loop can be recorded with
  Godot's `--write-movie`.
- **Not yet:** a modem sound under the dial-in, the dialogs over the desk (loot, upgrade, the end) still use the phosphor
  look, the player's own pencil route, and the contract as mission risk:
  each contract shaping how the subnet is best approached.


## Music styles for each place (2026-11-29, the maintainer's direction)

"A hybrid between composed and procedural throughout the whole game ... a
few seed themes/genres, and then we generate within those": some for early
fights, some for boss and sysop fights, some for the map and the shop. The
first slice is three places with their own style, to tune each one for
feel before the next layer (hand-written themes inside a style).

- **A style is a genre the composer works inside** (`music.json`,
  `styles`; `MusicStyle` in CarrierCore). It holds what the old top level
  held (modes, chord loops, tempo, arpeggio shapes, bass styles, the
  arrangement curve, the phrasing, the composer's odds) plus a **patch**:
  each pitched voice's wave (saw, square, triangle, sine), level, attack,
  decay, brightness, drive, reverb share and octave, and the kit's levels
  and the kick's pump. Every patch number is a percent of the synth's own
  default, so 100 everywhere is the original sound; the envelopes and
  filter shapes stay in the synth. A percent of a default that is 0 does
  nothing: the pad and the arpeggio have no drive, the bass sends nothing
  to the reverb, and the calm bass (two long notes a bar, below the
  style's `drivingFrom`) has no drive.
- **Each place names its styles** (`contexts`; `MusicContext`): `map`,
  `fight`, `sysop` (a fight against a sysop's machine or the root: the
  boss), `breach` and `crack`. With more than one, the music seed picks.
  The mood names the place (`MusicMood.context`): the contract map, a
  reward and an upgrade are `map`. The shop is not a place yet (M8).
- **Starter styles.** `grid` is the Tron-style sound as it was, unchanged
  (its patch is all 100, and the bundled rig's pinned track did not move);
  the fight, the breach and the crack play it. `desk`, for the map: 84 to 92
  BPM, dorian, mixolydian or lydian, triangle pads with a slow attack, a
  sine arpeggio with rests, an offbeat bass, a soft kick from depth 2 that
  never goes four on the floor below 95, 4 bars of every 8 without drums.
  `sysop`, for the boss: 124 to 130 BPM, phrygian, harmonic minor or
  phrygian dominant, everything in from the first bar, rolling or
  galloping bass with more drive, chords every bar, a backbeat from 15,
  2-bar breakdowns that stop at 60, more metal and glitches.
- **One key per run.** The root is the first draw of the music stream, from
  roots every style shares, so every place's track from one seed is in one
  key and the map and the fight sound like one piece. The rest of each
  track draws on from the same stream with its style's tables.
- **The switch waits for the downbeat.** The synth moves to the new
  place's track at the next bar: the old notes ring out under the new
  style's first chord, and its phrase starts afresh. An ending (root, a trace,
  a jack-out) plays out in the style it happened in, so a fight lost on
  the map's mood does not turn into the desk mid-collapse.
- **Auditioning.** `--music-audition CONTEXT:STRESS:DEPTH@SECONDS,...` on
  the Godot command line (`MusicAudition` in CarrierMusic; whole seconds)
  holds those moods on the music's clock instead of following the game, so each style can be heard, and recorded with
  `--write-movie`, on its own.
- **Not yet:** themes (a hand-written hook and bass figure per style that
  the composer varies), a style for the shop and the BBS (M8), and early
  versus late fights (runs, M8).

## Card art (2026-11-29, the maintainer's decision)

The maintainer compared three directions for card art on a prototype page
(glyph rain, a greyscale picture on a green monitor, vector wireframes) and
chose the first two together as beta art.

- **At rest, a picture on a monitor.** Each card has a greyscale picture,
  shown green with scanlines, glow on the highlights, grain and a slow
  refresh bar. It is the most legible of the three at hand size.
- **On arrival, glyph rain.** When a card comes into the hand, streams of
  a 5x7 pixel font fall through the art window and leave the picture
  behind them in glyph brightness; after about two seconds it settles into
  the monitor. The rain starts when `HandLayer` makes a face for a card
  it has not shown, so it plays while the card flies in from the draw pile;
  a face drawn again because a refusal came or went does not rain.
- **One shader, one picture per card.** `godot/project/shaders/card_art.gdshader`
  does both looks. The pictures are `godot/project/art/cards/<id>.png` for
  the contract deck and `godot/project/art/breach/<id>.png` for the breach
  deck; a breach card that shares a contract card's id and idea
  (DICTIONARY, KEYLOGGER, PHISH, OVERFLOW, PAYLOAD) uses its picture. Any
  greyscale image can replace one. A card without a picture shows rain
  that never settles.
- **The beta pictures are small 3D scenes**, one per card, written as
  signed-distance functions and baked to PNGs by `Tools/card-art/bake.cjs`
  (`Tools/card-art/README.md`). The game never renders them live.
- **Contract, breach and region breach cards.** The art is on
  `CardView.face` and `BreachCardView`. The region breach is the main
  design going forward (the maintainer, 2026-11-29): its hand cards are
  compact (168 by 214, a 152 by 56 picture) so that the hand fits under
  the region board, and each of your programs on the board shows a small
  picture under its power. The sysop's ICE has no picture. Region cards
  (`r-` ids) have their own pictures in `art/breach/`; five reuse a scene
  from another deck. The crack deck has no pictures yet.
- **Cards grew.** Contract cards went from 176 by 230 to 200 by 330, for a
  184 by 110 art window. Breach cards went from 168 by 196 to 168 by 262,
  for a 152 by 80 window that crops the picture top and bottom, so that
  the hand still fits under the breach screen. The CRT overlay over the whole screen also draws scan lines; the
  art's own scan lines are finer and sit under it.
- **A material per card, copied by Godot.** Each card's art gets
  `res://shaders/card_art.tres` through `duplicate()` and sets its own
  uniforms (time since arriving, dimmed, a rain seed, its cell and
  scanline counts). A `ShaderMaterial()` built in Swift leaked one material
  per card on every redraw; the copies are freed with their cards. The
  card's modulate, which `HandLayer` uses to tint and fade a moving card,
  multiplies the art. The shared resources (the base material, the glyph
  atlas, each picture once) still show as leaked when Godot quits, because
  SwiftGodot never gives those references back; the count does not grow
  while playing.
- **Not yet:** pictures for the crack deck, art on the loot
  dialog (it lists cards as buttons), art for ICE.

## Heavier boss variations (2026-11-29, the maintainer's direction)

"A bit more of a metal-inspired theme" for the boss, after a game's
final-boss anthem and the later instrumental work of an industrial
artist: "a couple variations that are electronic techno but also metal
inspired". As with the Tron direction, the style is the reference and not
the material: no melody, riff or chord loop from either.

- **Three new style options, each optional so the existing styles are
  unchanged** (`MusicStyle`): `voicing` (`seventh`, the default, or
  `power`: root, perfect fifth, octave and fifth above, whatever the
  mode), `beat` (`standard`, the default; `halftime`: the snare on 3 and
  heavy kicks around it; `double`: four on the floor, then the kick on every
  16th from the floor stress, the snare on 2 and 4), and `riff`.
- **The riff** (`MusicRiff`) is the metal guitar: power chords on two
  saws driven hard, doubled and panned apart. A seed composes its chug
  steps (the downbeat always) and the hits left to ring open
  (`MusicScore.riff`, `riffOpen`, drawn last and only in a riff style, so
  older styles compose exactly what they did). It has a depth and a stress
  from which it plays and a voice patch. In a breakdown only the downbeat
  plays, ringing through the bar.
- **Three variations, not yet given to a place:** `foundry` (industrial:
  96 to 104 BPM, phrygian, locrian or harmonic minor, half time, a muted
  riff from the first bar, flat-two and tritone root moves, loud metal and
  glitch), `anthem` (techno-metal: 140 to 148 BPM, harmonic minor, aeolian
  or phrygian dominant, a galloping riff under a bright lead arpeggio,
  double kick from stress 55), and `score` (film score: 88 to 96 BPM rising
  25%, a low repeated-note pulse, slow dark pads and a loud drone, no drums
  until depth 2, distorted low swells from stress 45). The `sysop` place
  still plays `sysop` until the maintainer picks.
- **Auditioning a style by name.** A `--music-audition` step whose place
  is not a `MusicContext` names a style, so a style can be heard before any
  place lists it.

## The band: written riffs, a guitar and a rock kit (2026-11-29, the maintainer's direction)

The heavier variations were "not enough": the maintainer wants the concept
albums of the same industrial artist, "heavy bass lines, electric guitar,
drums". Synths with distortion do not get there; a band does. Still the
style and not the material: the riffs are written for this game.

- **Written bars, the composed half.** A riff can carry `cells`: bars of
  16 steps, each a rest or semitones above the chord's root. A seed picks
  two (`MusicScore.riffNotes`), played in turn and following the chords; a
  note lasts until the next, so a one-step note is a palm-muted chug and a
  longer one rings. `bassCells` does the same for the bass
  (`bassNotes`), or `bassDoubles` has the bass double the riff an octave
  down. These are the first "themes" in the sense of "Music styles for
  each place": composed material the seed arranges.
- **The guitar** is an amplifier into a cabinet: two saws through one
  asymmetric saturation (`SynthVoice.driveFirst`, `bias`), then the
  filter. The root and the fifth go through the same saturation, so they
  grind against each other as a guitar's power chord does, and two takes
  are panned apart. A ringing root adds the octave.
- **The bass** is a driven saw filtered after the saturation, with a clean
  sine an octave under it.
- **The rock kit** (`MusicBeat.rock`): a kick with a beater's click, a snare
  with a shell, wires and a crack, toms, a crash opening every 8-bar
  phrase and a tom fill closing it. The kick gets busier with the stress,
  and a ghost snare joins near the top.
- **Two styles on it:** `grinder` (aggressive: 112 to 120 BPM, phrygian,
  locrian or aeolian, a chugging riff the bass doubles) and `wall` (92 to
  100 BPM, long ringing chords over a bass line of its own, 4-bar
  breakdowns). With `foundry`, `anthem` and `score`, they wait for the
  maintainer's pick; the `sysop` place still plays `sysop`.
- **The ceiling.** A synthesized guitar will not sound recorded. If the
  band is still short, the next step is recorded one-shots (licensed, or
  recorded for the game) played by the same composer, a decision for the
  maintainer.

## The boss plays the band (2026-11-29, the maintainer's decision)

"Grinder and the wall are fantastic ... use them for the boss." The `sysop`
place (a fight against a sysop's machine or the root) lists `grinder` and
`wall`, and the music seed picks one per rig, so a run keeps one boss
sound. The `sysop` style, `foundry`, `anthem` and `score` stay in
`music.json` for auditioning and later use; no place plays them.

## Themes for the map and the fights (2026-11-29, the maintainer's direction)

"Now let's add themes for the map and fights too", after the band's
written riffs. A style can carry a **lead theme** (`MusicLead`): written
melody bars, the style's hook.

- **Chord tones, not semitones.** A lead step is a rest or a chord tone, as
  the arpeggio counts them (0 to 3 are the root, third, fifth and seventh;
  each 4 more is an octave up, to 11), so a hook is in tune over every
  chord of every mode a seed can pick. A note lasts until the next.
- **Two on, two off.** A seed picks two bars (`MusicScore.leadNotes`, drawn
  after everything else, so the rest of a track is unchanged; the pinned
  bundled-rig track gained only its `leadNotes`). The lead plays them over
  two bars, then leaves two bars of space, so the hook comes and goes
  against the arpeggio.
- **The voice** sits an octave over the bass, held to the next note with a
  touch of detune, and sends half to the delay, so it echoes in the tempo.
  It has a depth and a stress from which it plays, and a voice patch.
- **`grid`** (the fights, the breach, the crack): four bars of a square-wave
  hook, from depth 2 and stress 20. **`desk`** (the map): three bars of a
  slow, sparse triangle melody, from depth 1. The band keeps its riffs and
  has no lead.

## The region breach, a spike (2026-11-29, the maintainer's direction)

The maintainer likes the breach's visuals and the idea of hacking the
server, not how the cards play, and asked for three regions with a win in
two of them, small hands of impactful cards, emergent complexity and
several play styles ([addendum 05](addendum-05-region-breach.md)).

- **Beside the chain, not instead of it.** `--mode regions` in Godot
  starts the same breach screen and run with `regions: true`
  (`BreachEngine.start`); the chain breach is unchanged, and no existing
  test or transcript moved. The region rules are in
  `BreachEngine+Regions.swift`; the numbers are `regions` and each card's
  `hits` in `breach.json`.
- **No mechanic flag.** The breach has no `RuleSet` (addendum 04, §13); the
  mode is a start parameter, as `owned` is.
- **The choices, from the kickoff talk:** the sysop is telegraphed, not
  hidden; regions are the server's attack surfaces (NETWORK, ACCOUNTS,
  SYSTEM), with the server's properties as each region's rule; no stakes
  button; the alarm stays the budget and the window is the clock.
- **First tuning:** PORT KNOCK hits NETWORK 4 and PAYLOAD SYSTEM 6, so one
  good card or combo breaks a weak lock. With 3 and 5, a careful bot rooted
  1 kiosk in 24 breaches.
- **The deck is seen about once** (the maintainer, the same day: "if we
  make this more like snap we would only draw the whole deck once"). In
  the region breach: 3 cards to start, 1 a turn, the hand kept, no
  reshuffle, energy 1 rising to 6 (`regions` in `breach.json`). With the
  chain's draw (5 a turn, discard, reshuffle) six turns saw a 10-card deck
  three times, so no card was scarce. The bot over 200 seeds: kiosk 51%,
  corporate 3%, sysop root 1% (the chain's starter: 60%, 4%, 2%).
- **Cards built for regions** (the maintainer: "we want cards to feel
  unique and powerful"). WORM (every unheld lock -2 a turn), ROOTKIT (the
  sysop cannot take regions back), PRIV ESC (+3 per region held), ZERO DAY
  (every lock -10), offered only in a region run (`regions.pool`). The
  YOUR RIG panel and the pick overlay now speak the region breach's words.
  Godot's `--deck` starts a run with a chosen deck, for testing and
  recording. The four are too strong (a corporate host goes from 3% to
  75% with them); tuning comes next.
- **The region breach becomes a contest** (the maintainer, after the
  second video: the regions' rules were not obvious, the sysop felt like
  background, and all cards felt the same). Locks are gone: each region is
  a fight between your programs and the sysop's ICE, and the higher power
  holds it. The sysop is a second player with its own deck, hand, energy
  and rig (`sysopRigs`, per role, to scale difficulty), and shows its next
  moves before you commit. Cards carry a power and one ability (ON PLAY,
  ONGOING, EACH TURN, HIDDEN, FINISHER). One rule per region, revealed a
  turn at a time, with a preview on every region when a card is picked
  up. Ambient feeds dim; words that mean nothing to the player go. The
  rules are in `BreachEngine+Contest.swift` and `+Sysop.swift`; the chain
  breach's code is back to what it was.
- **The sysop's rig is hidden at first** (the maintainer: the sysop's
  rig obscured at the start, its characteristics found while hacking in,
  affecting later turns). Its next moves stay visible; its energy, hand
  and deck start as `??`, and its traits (IDS, BACKUP TAPES, AUTO-PATCH,
  SECOND ADMIN, LAZY ADMIN) are hidden: one, two or three by role. They
  are found by firing, by holding a region (`intel`), or by FINGERPRINT
  and SNIFFER. The rules are in `BreachEngine+Traits.swift`.
- **The board talks, cards look like cards, the first fight is easy**
  (the maintainer, after the third video). No banners or pop-up text in
  the region breach; each region side is 4 fixed card slots (`slots`),
  enforced by the rules; the kiosk's sysop is softened (energy 1 to 2,
  PACKET FILTER, a gentler trait pool) so a careful player wins about 82%
  of kiosks and a careless one about 63%.
- **Noise is a difficulty layer; "ICE" leaves the screen** (the
  maintainer). `alarm` on a sysop rig: off on a kiosk (no alarm bar, no
  LOUD, no TRACE, no noise rules or traits), on for corporate and root.
  On-screen text says SYSOP for the sysop's side; ICE stays only in the
  card name BLACK ICE.
- **The region breach's words, after a review** (the maintainer: take all
  the recommendations, keep PHISH). Power is a badge, not text; one word
  per idea (CARD, SYSOP CARD, DELETED, POWER, LOUD); jargon renamed (KILL,
  BACKDOOR, DIAL-IN, PROBE, LOCKDOWN, AUDIT LOG, HARDENED, WATCHED LINE,
  ECHO, TRIPWIRE, ROOT SERVER); a new outcome, TIME UP (`BreachOutcome
  .timeUp`), so losing on the clock is not called a trace; repeated
  panels and log lines removed. The CPU name M486DX2/66, too close to a
  real product, is used outside this mode too and is left to a separate
  change.

- **After the region breach playtest** (the maintainer, 2026-11-30, on the
  agent playtest in `docs/playtest/2026-11-30-region-breach-agent.md`).
  The sysop stays deterministic, like a Slay the Spire enemy's intents,
  but stops wasting cards: no HONEYPOT on the last turn or where no card
  fits, and its cards go where they take a region back, not into empty
  regions. It breaks ties in a region order drawn each turn from the
  state's PRNG (`BreachBoard.regionOrder`), not always NETWORK first.
  JACK OUT keeps what was held when the turn began (`heldAtStart`), so a
  card played and then abandoned counts for nothing. PHISH respects 2400
  BAUD. Intel from holding a region comes when the turn ends, after the
  sysop's moves; ACCOUNTS shows the sysop's hand by card; FINGERPRINT
  draws a card when no trait is left to find. The preview names what
  KILL and PHISH would hit and what a known trait would do. The kiosk is
  harder (energy 1 to 3, FIREWALLs, one KILL SESSION and one LOCKDOWN):
  a careful bot wins about 90%, a careless one about 55% (it was 94% and
  84%). These change the region breach spike, which `--mode regions`
  already gates, so they take no flag of their own and change no golden
  transcript. The card pool review that the maintainer asked for is a
  separate proposal.

## The region breach's music (2026-11-29, the maintainer's direction)

"Region breach is all that matters: make sure the music applies to it."
It started the music but fed it the chain breach's mood (the alarm, which
a kiosk does not have, and the access chain), so the music barely moved,
and none of its events had cues. `MusicMood.region` and `MusicCue.region`
(CarrierMusic) read the contest instead; `MusicPlayer` uses them when the
breach has a board.

- **The place.** A server whose role is in `moods.regionFightRoles`
  (`music.json`: the kiosk) is a fight (`grid`, with its theme); any other
  (a corporate server, the root) is the sysop's own fight, the boss
  (`grinder` or `wall`). The validator checks each role exists.
- **The stress** is the window's clock (60% of the stress at the last
  turn), plus 20% more at the last turn for each region the player is
  short of the `hold` needed, or the alarm where the server has one,
  whichever is higher. Played from behind it climbs from 15 to 100 over
  the six turns; holding two, it ends at 60.
- **The depth** is the larger of the regions held and the clock (0 to 3
  over the window), and at least 1
  from the first turn. **The blow to come** is the window's last turn while
  the player is still short.
- **The cues:** a program run or growing is a blip; the sysop's ICE, a
  weakening or a trap set is a knock; a program deleted, a trap sprung or
  a trait firing is a strike; ICE deleted or taken is a crack; a rule, a
  trait or the sysop's rig coming to light is a tick; the endings as the
  breach's.

- **The region breach's card pool, rebalanced** (the maintainer, 2026-11-30:
  take the card pool review as proposed). The cheap cards are worth
  playing: WORM 2 cost and 0 power, BRUTE FORCE 3 power, DIAL-IN 2,
  FINGERPRINT 0 cost and 1 power (free bait for HONEYPOT), BACKDOOR 2,
  ROOTKIT 2 cost, PROBE 2, ZERO DAY 0 base power. The starter deck is 12
  cards. The reward pool holds no starter card: BOTNET, CASCADE, PRETEXT,
  SPOOF, MUTATOR, CRACKER, SUPERUSER, ZERO DAY, ROOTKIT, DOWNLOAD,
  OVERCLOCK, SOCIAL ENG, SMURF, SETUID and LOG WIPE. Four new abilities:
  `draw`, `energy` (next turn, `BreachBoard.energyNext`), `home` (more
  power in the region the card names) and `scrub` (alarm down). They sit
  in the region breach spike, which `--mode regions` gates, so they take
  no flag of their own: a flag comes if the region breach leaves the
  spike. With the new starter, a careful bot wins about 83% of kiosks,
  53% of corporate hosts and 35% of root servers; a careless one 52%, 19%
  and 7% (200 seeds each, a throwaway harness: the careful bot tries every
  set of up to three plays and scores the board after the sysop's shown
  moves; the careless one plays random legal cards).

- **A composable `power` ability and a 28-card reward pool** (the
  maintainer: the reward pool is where most of the time goes; abilities
  that give other cards power on play or each turn, power that stacks,
  power per sysop card across, and many other variations). One ability,
  `power`, with a trigger, a target and a scale, makes most of the new
  cards from data (`BreachEngine+Power.swift`). The pool, by play style,
  and each card's measured value are in
  [region-breach-cards.md](region-breach-cards.md). It sits in the
  region breach spike, like the abilities before it, so it takes no flag.

## A title menu (2026-11-30, the maintainer's request)

The maintainer asked for a menu screen and a playable build.

- **The game opens on a menu** (`MenuView`), not in a breach. It shows
  the four modes (BREACH RUN, REGION BREACH, CRACK, CONTRACT), each with a
  two-line briefing. For a contract it also shows the objectives from
  `objectives.json`, which closes "choosing the objective" from the Godot
  section's "Not yet". The other parts are a seed field (blank for a random
  seed; it takes what `Seed.parse` takes), DIAL IN, HOW TO PLAY and QUIT.
  DIAL IN runs the same start as the command line (`NoCarrierGame.start`).
- **A contract's briefing is derived** from its definition
  (`ObjectiveDefinition.briefing` in CarrierCore: the win, the fog, the
  starting alert, GHOST), so it follows a content change. The four modes'
  lines are hand-written in `MenuView.Mode`.
- **HOW TO PLAY is hand-written** and names no tuning number, so a balance
  change cannot make it wrong. A rule change can, so read it when one
  lands.
- **ESC pauses** any mode: RESUME, HOW TO PLAY, or HANG UP back to the
  menu, which abandons the game and stops the music. The pause is on its
  own canvas layer, under the CRT, and the hand ignores input while it is
  open. A `--live` recording holds while paused. ESC does nothing while an
  animation or a dial transition runs or a card is held, and on the Storage-full dialog it
  backs out of that dialog first. HANG UP forgets the game, its animation
  and its scripted inputs (`resetGame`). It is not a rule action, so no
  engine sees it.
- **DIAL IN starts a clean game**: only the launch's settings (music,
  CRT) carry over, not its `--actions`, `--live`, `--gallery` or breach
  options.
- **The end of a contract** offers NEW CONTRACT (the same objective, a new
  seed), SAME SEED AGAIN and MAIN MENU. The breach and crack end dialogs
  are unchanged; ESC reaches the menu from them.
- **Storage full**: taking contract loot asks which deck card to delete.
  This closes the second "Not yet" item.
- **An option that names a game skips the menu** (`--mode`, `--seed`,
  `--objective`, `--actions`, `--gallery`, `--live`, ...), so the smoke
  test, the screenshots and the recordings start as before. The smoke test
  also checks that a plain start reaches the menu. `--escape` presses ESC
  for a test, and `--seed` takes the `0x` form the screen shows.

