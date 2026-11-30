# Region breach: agent playtest, 2026-11-30

An agent played 13 region breaches in Godot's rules (seven kiosks, one of
them careless and one lazy; three corporate hosts; a two-fight run with a
card pick) and was asked whether it feels like floor 1 of Slay the
Spire: interesting, fun, with room to grow.

## Verdict

Not yet, but the bones are good. Corporate hosts are a real puzzle (turns
3 to 5 bring several threats at once on a tight energy and alarm budget),
rules and cards combine in ways the player discovers, the alarm bites on
corporate, and the traits make good gotchas.

## Findings, with the maintainer's answers

| Finding | Maintainer | Done |
|---|---|---|
| The sysop never reacts, so turn 6 is solved with perfect information; it wastes cards; its turn-1 move nearly always goes into NETWORK | Deterministic is right: Slay the Spire's enemies are too | It stays deterministic; it stops wasting cards; ties follow a region order drawn each turn |
| The kiosk is a walkover | Too easy | Kiosk energy 1 to 3, FIREWALLs, one KILL SESSION, one LOCKDOWN |
| Turn 1 has one right answer | Look at the card pool as a whole | Card pool review below, a proposal |
| Intel is cheap and thin; FINGERPRINT is dead | OK | Intel at the end of the turn; ACCOUNTS shows the hand; FINGERPRINT draws when nothing is hidden |
| The preview leaves things out; text glitches | A big problem | KILL and PHISH name their target; known TRIPWIRE and AUTO-PATCH show; ENERGY 4 OF 2 and HELD 2 OF 2 fixed |
| Deckbuilding has little pull | Expected for now | Nothing |

Two bugs, fixed: JACK OUT counted regions before the sysop's shown moves
landed (play a card on the last turn, jack out, keep the prize of a lost
fight); PHISH could overfill a 2400 BAUD region.

## Kiosk difficulty, measured

A greedy bot that tries every set of plays and scores the board after the
sysop's shown moves, against a bot that plays random legal cards, 300
seeds:

| | careful | careless |
|---|---|---|
| Before | 94% | 84% |
| After | 90% | 55% |

## Card pool review (a proposal, not built)

- **Numbers:** WORM to 2 cost and 0 power (on turn 1 it ends at 7 power
  for 1 energy); BRUTE FORCE 3 power; DIAL-IN 2 power; FINGERPRINT 0 cost
  and 1 power (free bait for HONEYPOT); BACKDOOR 2 power; ROOTKIT 2 cost;
  PROBE 2 power; ZERO DAY 0 base power.
- **A starter deck of 12**, adding a second DIAL-IN and PROBE. The number
  changes and the bigger deck only work together: corporate stays about
  as hard, and every 1-cost card is worth playing.
- **A reward pool without starter cards**, one payoff per archetype, with
  the abilities that exist: BOTNET (boost 2), CASCADE (per card 1),
  PRETEXT (steal 6, the answer to LOCKDOWN), SPOOF (cheap hidden),
  MUTATOR (grow 2), CRACKER (4 cost, 7 power), SUPERUSER (6 cost, 11
  power), plus ZERO DAY and ROOTKIT.
- **New abilities, in order:** draw, energy next turn, a home-region
  bonus, alarm down (the answer to TRACE), delete the strongest, move.
- **Gaps:** no draw, ramp or move; no answer to LOCKDOWN, HONEYPOT,
  ROTATE PASSWORDS or TRACE; nothing at 0, 4 or 6 cost; ECHO is weak
  with four ON PLAY cards.

## Questions for the next playtest

1. Does the kiosk now feel easy to win but possible to lose?
2. With the sysop's hand visible after ACCOUNTS, is holding ACCOUNTS worth
   aiming for?
3. Does the preview now say everything a play will do?
