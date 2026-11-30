# Region breach: the card pool

Status: built, 2026-11-30. The maintainer took the card pool review and
asked that the reward pool get most of the design time, with abilities
that combine: power for other cards on play or each turn, power that
stacks, power per sysop card across, "many many other variations".

The numbers are in `Sources/CarrierContent/Content/breach.json`. This
page says what each card is for.

## The `power` ability

One ability, three parts, so one rule makes many cards
(`BreachEngine+Power.swift`):

| Part | Values |
|---|---|
| `trigger` | `onPlay`, `ongoing`, `eachTurn`, `onYourPlay` (you play another card here), `onSysopPlay` (a sysop card lands here) |
| `target` | `self`, `others` (your other cards here), `yours` (all your cards here), `sysop` (the sysop's cards here: a cut) |
| `scale` | none, `yourCard`, `sysopCard`, `anyCard`, `regionHeld` |

- **One-shot triggers change power for good**, so they stack. An
  `ongoing` ability counts while its card stands.
- **Timing:**
  - ECHO runs an ON PLAY power twice.
  - EACH TURN powers act after GROW and before the sysop's moves, region
    by region.
  - A hidden card's power changes without an event, so its secret holds.
- **The card text is built from the parts:** `EACH TURN: +1 POWER PER
  SYSOP CARD HERE.`
- **Validation:**
  - Every `power` ability needs a trigger, a target and an amount.
  - An ongoing ability may not count regions held, because holding
    depends on power.
  - An ongoing ability may not cut the sysop.
  - A cut must be negative.

New variations are JSON. Ideas that fit the grammar now:
- a card that gives all your cards here +1 each turn;
- a card that grows by +1 per card of yours here, each turn;
- a cut on each sysop card that lands.

## The starter deck (12)

FINGERPRINT, BRUTE FORCE x2, DIAL-IN x2, PROBE, WORM, KILL, BACKDOOR,
PHISH, EXPLOIT, GHOST.

## The reward pool (28), by play style

Value is the change in wins when the card is added to the starter deck.
It is measured over 150 corporate seeds with a greedy bot (base: 81
wins), using a throwaway harness that is not committed. The bot cannot value future energy, the alarm, or setting up a
stack, so those cards measure low. Read the number as a floor for them.

| Style | Card | Cost | Power | Ability | Value |
|---|---|---|---|---|---|
| Swarm | BOTNET | 3 | 1 | ONGOING: your other cards here +2 | +24 |
| Swarm | PING FLOOD | 1 | 2 | WHEN YOU PLAY HERE: +1 power | +2 (stack) |
| Swarm | ZOMBIE | 2 | 1 | ON PLAY: your other cards here +1 | +11 |
| Swarm | CASCADE | 3 | 1 | ONGOING: +1 per other card here | +26 |
| Swarm | MAILBOMB | 4 | 1 | ON PLAY: your other cards here +2 | +23 |
| Grow | MUTATOR | 4 | 1 | EACH TURN: +2 power | +11 |
| Grow | INCUBATOR | 3 | 1 | EACH TURN: your other cards here +1 | +25 |
| Grow | LOGIC BOMB | 2 | 0 | EACH TURN: +1 per sysop card here | +9 |
| Stealth | SPOOF | 2 | 2 | HIDDEN | +13 |
| Stealth | DEAD DROP | 5 | 5 | HIDDEN | +30 |
| Stealth | ROOTKIT | 2 | 2 | ONGOING: your cards here cannot be deleted | +8 |
| Disrupt | PRETEXT | 4 | 0 | ON PLAY: steal a sysop card up to 6 | +25 |
| Disrupt | SCRAMBLER | 2 | 1 | ON PLAY: sysop cards here -3 | +10 |
| Disrupt | PACKET SURGE | 3 | 1 | EACH TURN: sysop cards here -1 | +15 |
| Disrupt | COUNTERTRACE | 2 | 1 | WHEN THE SYSOP PLAYS HERE: +2 power | +9 |
| Disrupt | MIRROR | 3 | 1 | ONGOING: +2 per sysop card here | +23 |
| Tempo | DOWNLOAD | 1 | 1 | ON PLAY: draw 1 | +17 |
| Tempo | WAREZ | 3 | 1 | ON PLAY: draw 2 | +25 |
| Tempo | OVERCLOCK | 1 | 1 | ON PLAY: +2 energy next turn | -7 (bot) |
| Tempo | LOG WIPE | 0 | 1 | ON PLAY: alarm -15 | -8 (bot) |
| Home | SOCIAL ENG | 2 | 1 | ONGOING: +3 in ACCOUNTS | +15 |
| Home | SMURF | 2 | 1 | ONGOING: +3 in NETWORK | +7 |
| Home | SETUID | 2 | 1 | ONGOING: +3 in SYSTEM | +7 |
| Big | CRACKER | 4 | 7 | LOUD 3 | +24 |
| Big | SUPERUSER | 6 | 11 | LOUD 2 | +15 |
| Big | ZERO DAY | 6 | 0 | ONGOING: +2 per other card here | +12 |
| Momentum | BACKBONE | 3 | 1 | ON PLAY: +2 per region you hold | +19 |
| Momentum | CHAIN REACTION | 3 | 0 | ON PLAY: +2 per your other card here | +25 |

Tuning after the first measurement:
- **DEAD DROP:** 4 cost, 6 power (+35) → 5 cost, 5 power.
- **ZERO DAY:** 5 cost (+34) → 6.
- **PING FLOOD:** 1 power, +1 (−1) → 2 power, +1.
- **SCRAMBLER:** −2 (+4) → −3.
- **LOG WIPE:** 1 cost → 0.

## What to look at next

- **Stealth is the strongest style** (GHOST in the starter deck, DEAD DROP),
  because the sysop's planner cannot see a hidden card at all. The
  answer belongs on the sysop's side, for example a THE HUNTER card that
  reveals or sweeps.
- **The bot undervalues** the stack (PING FLOOD), energy (OVERCLOCK) and
  the alarm (LOG WIPE). A person's playtest decides these.
- **Pictures:** the 26 cards added since the art landed have none yet. They show the glyph rain
  until art lands.
