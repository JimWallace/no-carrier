# Documentation index

| Document | What it holds |
|---|---|
| [design/kickoff.md](design/kickoff.md) | The original design brief: pitch, rules, content, architecture, milestones. Kept as written. |
| [design/decisions.md](design/decisions.md) | Every choice made where the brief is ambiguous, and every change after a playtest. Newer than the brief. |
| [design/addendum-01-contracts.md](design/addendum-01-contracts.md) | Contract objectives (Exfiltration, Sabotage, Backdoor, ...), Noise and Alert, access, fog of war, modifiers, the BBS board. Milestones M5 to M9; not started until the M3 playtest. |
| [design/addendum-02-implants-and-rulesets.md](design/addendum-02-implants-and-rulesets.md) | Rule sets and mechanic flags (§1, applies now), implants, the auto-pressure experiment, difficulty layers. Only §1 is built; the rest waits for the MVP playtest. |
| [design/addendum-04-breach.md](design/addendum-04-breach.md) | The breach: an attack chain of programs against a generated server, with a prize at every depth and the choice of when to jack out. Prototype built. |
| [design/addendum-05-region-breach.md](design/addendum-05-region-breach.md) | The region breach: the server as three regions, each a lock; hold 2 of 3 when the 6-turn window closes. Spike in Godot, `--mode regions`. |
| [design/addendum-06-sysop-as-player.md](design/addendum-06-sysop-as-player.md) | Proposal: the sysop as a second player: personality decks, card behaviours found by watching, cards held ready after your turn, and the card pool review. |
| [design/region-breach-cards.md](design/region-breach-cards.md) | The region breach's card pool: the composable `power` ability, the 12-card starter deck and the 28-card reward pool by play style, with each card's measured value. |
| [design/addendum-03-code-cracking.md](design/addendum-03-code-cracking.md) | Replacing the card fight with a Mastermind-style code puzzle. Only the `carrier crack` prototype is built. |
| [playtest/README.md](playtest/README.md) | How playtest notes are written. The dated notes sit beside it. |
| [playtest/2026-11-27-m2.md](playtest/2026-11-27-m2.md) | The M1 and M2 playtest: what to run and the questions to answer. |
| [playtest/2026-11-27-m3.md](playtest/2026-11-27-m3.md) | The M3 playtest: one contract, and its questions. |
| [playtest/2026-11-27-m4-sim.md](playtest/2026-11-27-m4-sim.md) | The first simulation: the greedy bot never wins, and why. |
| [playtest/2026-11-28-m5.md](playtest/2026-11-28-m5.md) | The M5 playtest: Noise, Alert, access and fog on the test objective. |
| [playtest/2026-11-28-m6.md](playtest/2026-11-28-m6.md) | The M6 playtest: EXFILTRATION. |
| [playtest/2026-11-28-crack.md](playtest/2026-11-28-crack.md) | Claude plays the `carrier crack` prototype once: the deduction is fun, but too easy, and the deck does not matter yet. |
| [playtest/2026-11-28-crack-tuning.md](playtest/2026-11-28-crack-tuning.md) | Crack difficulty by simulation: the guess limit, probes, dials, code length and symbol count. |
| [playtest/2026-11-29-card-impact.md](playtest/2026-11-29-card-impact.md) | Making card impact visible: the layer readouts, flavor, previews and files, and the three experiment flags. |
| [playtest/2026-11-29-region-breach.md](playtest/2026-11-29-region-breach.md) | The region breach spike: how to play it, the recorded fight, and the questions. |
| [playtest/2026-11-30-region-breach-agent.md](playtest/2026-11-30-region-breach-agent.md) | An agent playtest of the region breach (13 fights), the maintainer's answers, the fixes, and the card pool review. |
| [playtest/2026-11-28-claude-mcp.md](playtest/2026-11-28-claude-mcp.md) | Claude's playtest through MCP: seven contracts, the bot findings checked, replays. |

The Godot frontend is described in [godot/README.md](../godot/README.md): how to build it, how to play it on a Mac, and its test options.

Maintenance procedures for the nightly steward are in
[Tools/maintenance/](../Tools/maintenance/README.md).

The beta card art, and how to bake or replace a picture, is in
[Tools/card-art/](../Tools/card-art/README.md).
