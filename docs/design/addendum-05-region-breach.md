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

## 2. Your side

- **The draw.** 3 cards to start, 1 a turn, the hand kept, no reshuffle.
  The 10-card starter shows 9 of its cards in a breach. Energy ramps from
  1 to 6.
- **A card is a program with a power and at most one ability.** Pick it
  up, see what it would do in each region, and drop it on one.

| Card | Cost | Pwr | Ability |
|---|---|---|---|
| BRUTE FORCE | 1 | 2 | none: cheap and loud |
| SSH TUNNEL | 1 | 1 | none: quiet |
| EXPLOIT | 3 | 5 | none: big and loud |
| WORM | 1 | 1 | EACH TURN: +1 PWR |
| KILL -9 | 2 | 1 | ON PLAY: delete the weakest ICE here |
| PHISH | 3 | 0 | ON PLAY: steal an ICE here of 3 PWR or less |
| KEYLOGGER | 2 | 1 | ONGOING: your other programs here +1 |
| ROOTKIT | 3 | 2 | ONGOING: your programs here cannot be deleted |
| GHOST | 3 | 4 | HIDDEN: the sysop cannot see it |
| ZERO DAY | 5 | 2 | FINISHER: +2 PWR per other card here |

ZERO DAY is a pick, not a starter card.

## 3. The sysop's side

The sysop is a second player with **its own rig, deck and hand**, shown
on the right where THE SERVER was. Each turn it draws, gains energy on
its own curve, and **shows its next moves** on the regions they target
before you commit. At the end of your turn it plays them.

| Sysop card | Cost | Does |
|---|---|---|
| FIREWALL | 1 | ICE +3 here |
| BLACK ICE | 3 | ICE +6 here |
| KILL SESSION | 2 | deletes your strongest program it can see here |
| ROTATE PASSWORDS | 2 | your programs here -2 |
| HONEYPOT | 1 | the next card you play here is deleted |
| TRACE | 1 | alarm +12 |

**Its rig scales difficulty** (`sysopRigs` in `breach.json`): per server
role, its CPU, energy curve, hand, draw and deck. A kiosk's sysop has 1 to
3 energy and mostly FIREWALLs; a corporate host's has 1 to 5 and BLACK
ICE; a sysop root's starts at 2 with a deeper deck. A later difficulty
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
  sysop root. The panel shows how many are hidden.

| Trait | Does |
|---|---|
| IDS | each LOUD card you play raises ICE +1 where it lands |
| BACKUP TAPES | once: the first region you hold gets ICE +4 |
| AUTO-PATCH | every 2nd turn, your weakest program in SYSTEM dies |
| SECOND ADMIN | on turn 4 it has 2 more energy |
| LAZY ADMIN | it sleeps through turn 1 (a weakness, kiosk only) |

**Three ways to find them out:**

- **A trait shows when it first fires,** with a banner: the surprise.
- **Holding a region is intel** (`intel`), once per region: NETWORK shows
  its deck; ACCOUNTS its hand and one trait; SYSTEM its energy and one
  trait.
- **Recon cards:** FINGERPRINT (ON PLAY: reveal one trait) and SNIFFER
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
| DISK CACHE | ON PLAY abilities here happen twice |
| /VAR/LOG | cards here make 200% noise |
| AIR GAP | only quiet cards here |
| BASTION HOST | sysop ICE here +2 |

## 6. The screen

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

## 7. First numbers

A planner that keeps its two best regions ahead, with the starter deck:
a corporate host rooted 111 of 200 seeds. With the hidden traits: 82 of
300. Untuned.

## 8. Open

- Intel is cheap on turn 1: an empty region falls to one card and gives
  its intel at once. Intel could wait for the end of the turn.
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
