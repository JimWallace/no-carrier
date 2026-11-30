# NO CARRIER — Addendum 05: The Region Breach

> Status: **spike built** (`--mode regions` in Godot). The maintainer's
> direction, 2026-11-29: keep the breach's look and the idea of hacking a
> server; play it like a card game with locations, with three regions and
> a win in two. Second pass, the same day, after the first video: the
> regions' rules must be obvious and tied to the cards, the sysop must be
> a visible adversary fighting over each region, every card must do
> something different on the board, and no word stays on screen unless it
> means something to the player. The chain breach (addendum 04) is
> unchanged.

## 1. The fight

The server is three regions: NETWORK, ACCOUNTS, SYSTEM. Each is a fight
between **your programs** and **the sysop's ICE**. The side with more power
holds the region; the sysop holds a tie. When the **connection window**
(6 turns) closes, holding **2 of 3** gives ROOT; fewer, and the line drops
with only what was banked. JACK OUT keeps the prize for the number of
regions held. The alarm stays the budget: a trace ends the breach.

**Four slots a side.** Each region holds at most 4 of your cards and 4 of
the sysop's (`slots`), as in a card game with locations. A full side
refuses another card; the sysop does not plan ICE into a full region.

## 2. Your side

- **The draw.** 3 cards to start, 1 a turn, the hand kept, no reshuffle.
  The 10-card starter shows 9 of its cards in a breach. Energy ramps from
  1 to 6.
- **A card is a program with a power and at most one ability.** Pick it
  up, see what it would do in each region, and drop it on one.

| Card | Cost | Pwr | Ability |
|---|---|---|---|
| BRUTE FORCE | 1 | 2 | none: cheap and loud |
| DIAL-IN | 1 | 1 | none: quiet |
| EXPLOIT | 3 | 5 | none: big and loud |
| WORM | 1 | 1 | EACH TURN: +1 PWR |
| KILL | 2 | 1 | ON PLAY: delete the weakest ICE here |
| PHISH | 3 | 0 | ON PLAY: steal an ICE here of 3 PWR or less |
| BACKDOOR | 2 | 1 | ONGOING: your other programs here +1 |
| ROOTKIT | 3 | 2 | ONGOING: your programs here cannot be deleted |
| GHOST | 3 | 4 | HIDDEN: the sysop cannot see it |
| ZERO DAY | 5 | 2 | ONGOING: +2 power per other card here |

ZERO DAY is a pick, not a starter card.

## 3. The sysop's side

The sysop is a second player with **its own rig, deck and hand**, shown
on the right where THE SERVER was. Each turn it draws, gains energy on
its own curve, and **shows its next moves** on the regions they target
before you commit. At the end of your turn it plays them.

| Sysop card | Cost | Does |
|---|---|---|
| FIREWALL | 1 | ICE +3 here |
| LOCKDOWN | 3 | ICE +6 here |
| KILL SESSION | 2 | deletes your strongest program it can see here |
| ROTATE PASSWORDS | 2 | your programs here -2 |
| HONEYPOT | 1 | the next card you play here is deleted |
| TRACE | 1 | alarm +12 |

**Its rig scales difficulty** (`sysopRigs` in `breach.json`): per server
role, its CPU, energy curve, hand, draw and deck. A kiosk's sysop has 1 to
3 energy and mostly FIREWALLs; a corporate host's has 1 to 5 and BLACK
ICE; a root server's starts at 2 with a deeper deck. A later difficulty
layer can swap in a stronger rig with no code.

It plays where it hurts: KILL SESSION at your strongest seen program, ICE
where you lead by little, ROTATE where you have the most programs, a
HONEYPOT where you are behind but close. It cannot see HIDDEN programs.

## 4. The sysop's hidden rig

The maintainer, 2026-11-29: the server reveals itself as you get in, so
the sysop's rig should too, with something to discover that changes the
later turns. Its next moves stay fully visible; the mystery is its rig.

- **Its numbers start as `??`**: energy, hand (and its card backs), deck.
- **Its traits start hidden.** Each sysop rig hides some (`traits`, drawn
  from `traitPool`): one on a kiosk, two on a corporate host, three on a
  root server. The panel shows how many are hidden.

| Trait | Does |
|---|---|
| TRIPWIRE | each LOUD card you play raises ICE +1 where it lands |
| BACKUP TAPES | once: the first region you hold gets ICE +4 |
| AUTO-PATCH | every 2nd turn, your weakest program in SYSTEM dies |
| SECOND ADMIN | on turn 4 it has 2 more energy |
| LAZY ADMIN | it sleeps through turn 1 (a weakness, kiosk only) |

**Three ways to find them out:**

- **A trait shows when it first fires,** with a banner: the surprise.
- **Holding a region is intel** (`intel`), once per region, read when
  the turn ends, after the sysop's moves: NETWORK shows its deck; ACCOUNTS
  its hand, card by card, and one trait; SYSTEM its energy and one trait.
- **Recon cards:** FINGERPRINT (ON PLAY: reveal one trait; none left: draw 1) and PROBE
  (ON PLAY: reveal its rig). FINGERPRINT is in the starter deck; both are
  picks.

## 5. Region rules

Each region has one rule, dealt from a pool per server and revealed one a
turn (NETWORK on turn 1, ACCOUNTS on 2, SYSTEM on 3). A rule applies only
once revealed. It shows in the region's header in big words, and a card
picked up shows its result in each region (`PWR 5 (OPEN PORT +2)`, or
`ONLY QUIET CARDS HERE`).

| Rule | Does |
|---|---|
| OPEN PORT | your programs here +2 |
| 2400 BAUD | only 2 of your programs fit here |
| ECHO | ON PLAY abilities here happen twice |
| AUDIT LOG | cards here make 200% noise |
| WATCHED LINE | only quiet cards here |
| HARDENED | sysop ICE here +2 |

## 6. The screen

After the third video (the maintainer): the banners and pop-up text that
called out every action are gone in the region breach; the board does
the talking with flashes, shakes and card motion. Cards on the board look
like cards: each side of a region is a row of 4 card-sized slots, empty
ones drawn as outlines, so a region never grows. The NET panel is not
shown in this mode (it took the room the board needs).


- **Middle:** the turn boxes and the goal, then the three regions. Each
  shows its rule, the sysop's ICE and total, the sysop's next move there,
  a tug bar, your programs and total, who holds it, and the preview of the
  card picked up. Then JACK OUT.
- **Left:** your rig, as a mirror of the sysop's: energy and draw.
- **Right:** the sysop's rig: CPU and energy, hand (as card backs), deck,
  and its next moves.
- **Atmosphere:** TTY0, the NET panel and SYSLOG are dimmed: mood, not
  information. HOLD FOR prizes, property readouts and lock numbers are
  gone.
- Every play and every sysop move plays out where it happens: the card
  slams into its region, deleted cards flash red, steals flash bright,
  and each sysop card is called out as it lands.

## The words on screen

A review of every word in this mode (2026-11-29) set these rules:

- **Power is a badge**, a big number on the card's top row and on each
  board card. Card text is the ability alone: `ON PLAY: DELETE THE
  SYSOP'S WEAKEST CARD HERE.`
- **One word per idea.** CARD for yours and SYSOP CARD for the sysop's;
  DELETED for removal; POWER in prose; LOUD for noise. No ICE.
- **Jargon renamed:** KILL -9 is KILL, KEYLOGGER is BACKDOOR, SSH TUNNEL
  is DIAL-IN, SNIFFER is PROBE, BLACK ICE is LOCKDOWN, /VAR/LOG is AUDIT
  LOG, BASTION HOST is HARDENED, AIR GAP is WATCHED LINE, DISK CACHE is
  ECHO, IDS is TRIPWIRE, and the role SYSOP ROOT is ROOT SERVER. FINISHER
  folds into ONGOING. PHISH stays.
- **Losing on time says so:** the outcome is TIME UP (not a trace), and
  JACK OUT reads `JACK OUT NOW: KEEP CREDENTIALS (2 HELD AT TURN START)`:
  it keeps what was held when the turn began.
- **Two rigs, mirrored, as hardware:** each rig lists its machine part by
  part, with what each part does here: the CPU is energy, the cache is
  the hand and draw, the disk is the deck; RAM and the modem only explain
  (the maintainer: the tech specs are the interesting part). The sysop's
  parts come from its rig in `breach.json` (`parts`, so a harder server
  can show a bigger machine) and show `??` until intel reveals them: the
  cache with its hand, the disk with its deck, the CPU and the rest with
  its energy.
- **Nothing repeated:** the header's TURN is not shown in this mode; the sysop panel lists only moves with no region (TRACE);
  the log does not repeat the sysop's plan or print a sysop card twice.
- **Telegraph:** `NEXT: FIREWALL 3`, `NEXT: KILL SESSION: DELETES YOUR
  STRONGEST`. Unknown traits read `?? UNKNOWN TRAIT` (how to find them is a
  tooltip); the sysop's CPU model is a tooltip on its panel.

## 7. Difficulty

The first fight of a run is a kiosk; it should be easy to win and still
possible to lose. The kiosk's sysop rig is tuned for that: energy 1 to 2,
a deck of mostly PACKET FILTER (SYSOP +2, a kiosk card), one FIREWALL, two
HONEYPOT and a ROTATE PASSWORDS, and one trait from LAZY ADMIN or SECOND
ADMIN.

**Noise is a difficulty layer** (the maintainer, 2026-11-29). A sysop rig
says whether noise counts (`alarm`). On a kiosk it does not: no alarm bar,
no LOUD or QUIET on the cards, no TRACE in its deck, and no rule or trait
about noise (AUDIT LOG, WATCHED LINE, IDS) is dealt. Corporate hosts and sysop
roots count it, so noise is something the player learns as the run gets
harder.

**"ICE" is not on the screen.** The sysop's side is "SYSOP" everywhere:
"SYSOP +3", "SYSOP CARDS HERE +2". LOCKDOWN keeps its name, as flavour.

Measured over 500 seeds with the starter deck:

| Server | Careful player | Careless player |
|---|---|---|
| KIOSK | 71% | 75% |
| CORPORATE HOST | 37% | 12% |
| ROOT SERVER | 10% | 3% |

The careful player is a planner that reads the sysop's shown moves and
plays one card at a time for the best board after them. On a kiosk it
is too timid (it holds cards that would win when played), so the
careless player does better there; a person who plans and plays their
hand should do better than both. The careless player plays every card it
can afford into a random region. Corporate and root are meant to be won
with picks from earlier fights.

## 8. First numbers

A planner that keeps its two best regions ahead, with the starter deck:
a corporate host rooted 111 of 200 seeds. With the hidden traits: 82 of
300. Untuned.

## 9. Open

- The sysop's plan is fixed when it is shown. If you change the board, a
  shown move can land on less than it aimed at (a KILL SESSION on an empty
  region does nothing). That is the telegraph's promise; say whether it
  feels fair.
- The sysop's scoring weights are in Swift (`BreachEngine+Sysop.swift`),
  as are the energy ramp step (+1 a turn) and the reveal pace (one region
  a turn). They should move to `breach.json` with the difficulty layer.
- Face-down sysop cards, for a little bluff.
- More region rules, and rules drawn from the server's properties.
- More cards per play style (engine, fortress, snowball, finisher,
  stealth, social), toward a 35 to 40 card pool.
- `carrier breach --sim` for the region breach, and a difficulty layer
  over the sysop rigs.
