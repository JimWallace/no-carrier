# Addendum 06: the sysop as a player

Status: proposal, 2026-11-30. It builds on [addendum 05](addendum-05-region-breach.md)
and the agent playtest of 2026-11-30
([playtest note](../playtest/2026-11-30-region-breach-agent.md)).

## 1. The problem

The playtest's top finding was that the sysop is a puzzle, not a player.
The maintainer's direction:

- The sysop stays **deterministic**, as an enemy in Slay the Spire is.
- It should **feel like a second player** fighting over each region.
- Its cards have **flavour**, and **no intent written on them**. The
  player learns what a card does by watching it.

An opponent feels like a player when four things hold:

1. **It has a plan you can recognise.** You can say "this admin walls
   up and baits" or "this one hunts my best card".
2. **It answers what you did**, even if late, and even by fixed rules.
3. **It spends what it has**, and you can see the trade-off.
4. **You can read it, bait it and outplay it.**

The sysop today has the telegraph (point 4 in part) and nothing else.

## 2. Sysop decks with a personality

Each sysop rig plays one **personality**: a deck built around one idea,
the way a player's archetype is. A role draws one from its pool with the
state's PRNG, and the player finds out which one by watching it play, as
a trait is found. Proposed first three:

| Personality | Plan | Feels like |
|---|---|---|
| THE PARANOID | Walls and traps: cheap blockers, HONEYPOTs, rule changes that favour defence | An admin who locks everything down |
| THE HUNTER | Removal and pressure: deletes your best card, follows your plays, TRACE | An admin watching the logs, coming for you |
| THE PATCHER | Slow strength: its cards grow, it weakens yours over time, AUTO-PATCH | A machine that gets harder the longer you stay |

The kiosk plays a small version of one personality. Corporate and root
play fuller ones, with stronger rig parts (energy, hand, deck) as the
difficulty scale.

## 3. Behaviour lives in the data, not on the card

A sysop card face shows its **name, cost, power and a line of flavour**
(`"THE NIGHT SHIFT CHECKS THE LOGS."`), and nothing about how it is
aimed. Each card has a fixed **behaviour** in the content, which says
where it goes. Proposed behaviours:

| Behaviour | Where it goes |
|---|---|
| `strongest` | Where your power is highest |
| `losing` | Where the sysop is behind by the least it can make up |
| `follow` | Where you played your last card |
| `empty` | Where neither side has a card |
| `home` | Its own region, named in the card |
| `widest` | Where you have the most cards |

The same card always behaves the same way, so the player can learn it.
A behaviour is found the first time the card plays, and the sysop panel
then lists it beside the card name. That is the reveal again, not text
on the card. Ties go to the turn's region order (`regionOrder`), drawn
from the state's PRNG as now.

## 4. Two timings: shown, and ready

- **Shown** (today's cards): planned at the start of your turn and
  telegraphed on its region.
- **Ready**: a face-down card the sysop holds over a turn. The board
  shows that a card is ready, and not which card or where. It resolves
  after you end your turn, by its behaviour, against the board you left.
  This is how the sysop answers what you did, deterministically. A
  `follow` card that is ready punishes the region you just piled into. A
  `strongest` card makes stacking one region risky.

Each personality has a few ready cards. The sysop's energy pays for them
when they are readied, so the telegraph shows fewer shown moves on a turn
when it holds one back. That is a trade-off the player can see.

## 5. Plans over several turns

Some cards announce a move for a later turn: `"TURN 4: LOCKDOWN INTO
SYSTEM"`. The player can race it, bait it or disrupt it. One per fight
at most, for the corporate and root personalities.

## 6. Home ground

The sysop owns the server. Some of its cards change a region's rule
(`"SYSTEM IS NOW HARDENED"`), within the six rules there are. A rule it
sets shows on the region as rules do now.

## 7. The player's side: the card pool review

The review is in the playtest note. These changes fit this addendum and
go in with it, as JSON wherever the abilities already exist:

- **Numbers:** WORM 2 cost, 0 power; BRUTE FORCE 3 power; DIAL-IN 2
  power; FINGERPRINT 0 cost, 1 power; BACKDOOR 2 power; ROOTKIT 2 cost;
  PROBE 2 power; ZERO DAY 0 base power.
- **Starter deck of 12:** FINGERPRINT, BRUTE FORCE x2, DIAL-IN x2, PROBE,
  WORM, KILL, BACKDOOR, PHISH, EXPLOIT, GHOST.
- **A reward pool without starter cards**, one payoff for each style:
  BOTNET, CASCADE, PRETEXT, SPOOF, MUTATOR, CRACKER, SUPERUSER, ZERO DAY,
  ROOTKIT.
- **New abilities, in order:** draw, energy next turn, a bonus in a named
  region, alarm down. Each is a new `Operation` case, its rule and a test.

The ready cards change what the player needs: a card that sees or
cancels a ready card (`PROBE` could show one) becomes the recon that the
playtest found missing.

## 8. Rules and flags

All of this sits inside the region breach spike, which `--mode regions`
gates. Personality, behaviour and timing are content fields: a sysop
card without a behaviour plays as today's cards do, so today's decks
keep working while the new ones are tried.

## 9. Open

- Should a found personality show by name, or only through its found
  behaviours?
- How many ready cards per turn: one at most, or as many as energy
  allows?
- Does a ready card show which region it will hit once the player ends
  the turn, before it resolves (a beat for the animation), or only when
  it lands?
