# NO CARRIER — Addendum 05: The Region Breach

> Status: **spike built** (`--mode regions` in Godot). The maintainer's
> direction, 2026-11-29: keep the breach's look and the idea of hacking
> the server, change how the cards play; take from games that score lanes
> or locations, with three regions and a win in two of them. Aims:
> emergent complexity, small hands of cards whose impact shows on the
> server, and room for several play styles. It sits beside the chain
> breach (addendum 04), which is unchanged.

## 1. The idea

The server is three **regions**, side by side. Each has a **lock**.
Programs hit a lock; at 0 the region is the player's. The sysop takes
regions back, and a lock taken back is whole again. The **connection
window** is 6 turns: when it closes, holding **2 of 3** gives ROOT, and
fewer drops the line with only what was banked. JACK OUT at any time
keeps the prize of the deepest region held, as in the chain.

| Region | Access held | Lock | Prize while held | The server's say |
|---|---|---|---|---|
| NETWORK | FOOTHOLD | 4 | RECON (banked) | its services decide which tools work |
| ACCOUNTS | LOGIN | the password meter: 6 weak, 18 strong | CREDENTIALS | the hidden policy |
| SYSTEM | SHELL | 6, or 10 on a patched kernel | DATA | the hidden kernel |

## 2. What changes from the chain

- **The deck is seen about once** (the maintainer's direction, as in a
  card game with locations): 3 cards to start, 1 drawn each turn, the hand
  kept between turns, no reshuffle. The 10-card starter shows 9 of its
  cards in a breach. Energy ramps: 1 on turn 1, up to 6. All in
  `regions` in `breach.json`.
- **No order.** A program's `needs` (access) do not apply: any region can
  be hit first. Server properties (`needsTags`, `anyTags`), owned
  neighbours and the OVERFLOW-then-PAYLOAD setup still do.
- **Programs hit locks** (`hits` in `breach.json`): PORT KNOCK NETWORK -4,
  PAYLOAD SYSTEM -6, KERNEL EXPLOIT SYSTEM -10, and so on. Password
  chippers hit ACCOUNTS, which is the password meter. A region's access
  comes only from breaking its lock; a program still gives the rest
  (FILES, HASHES). No program gives ROOT: only the window does.
- **WAIT FOR ADMIN** breaks SYSTEM when its 3 turns are up, if it still
  runs.
- **The sysop aims at regions.** CLOSES A PORT takes NETWORK, ROTATES
  PASSWORDS takes ACCOUNTS, KILLS YOUR SESSION takes SYSTEM, PATCHES THE
  KERNEL makes SYSTEM's lock harder the next time it resets. It does not
  plan a move against a region the player does not hold. Its telegraph
  shows on the region it aims at.
- **The alarm is the budget.** Every LOUD point still costs 7 alarm, and
  a trace still ends the breach. With 6 turns and the sysop retaking
  regions, the player cannot fight for all three: choosing which two is
  the game.

## 3. Cards built for regions

The maintainer, 2026-11-29: cards should feel unique and powerful. A first
four, each changing what the board does rather than adding a number. They
are offered only after a region breach (`regions.pool`).

| Card | Cost | Loud | Does |
|---|---|---|---|
| WORM | 3 | 1 | daemon: every lock you do not hold -2, every turn |
| ROOTKIT | 4 | 0 | daemon: the sysop cannot take your regions back |
| PRIV ESC | 2 | 1 | SYSTEM -2, +3 for every region held |
| ZERO DAY | 5 | 0 | every lock -10 |

They answer different plans: WORM is an engine that pays across the
window, ROOTKIT turns the sysop's pressure into alarm (it plans TRACES
instead), PRIV ESC rewards holding early, and ZERO DAY is the top of the
energy ramp. Two daemons fill the 2 RAM slots, so WORM and ROOTKIT
compete. New fields: a card's `bonusPerHeld`, a daemon's `hitsPerTurn`
and `guardsRegions`.

**They are too strong as they stand.** A deck of the four with 6 starter
cards roots a corporate host 75% of the time, against 3% for the starter.
That is the point of showing them: the next tuning pass decides how
powerful "powerful" is.

## 4. The screen

The breach screen is the same: the two rigs, TTY0, the NET panel, the
sysop, SYSLOG, the hand, the soundtrack, the run and its picks. Only the
middle changes: the window as a box per turn and HOLD 2 OF 3, then the
three region panels (lock bar, what the server's properties say, the
prize, HELD or LOCKED, the sysop's move if it aims there), then JACK OUT.
A hit drops the lock bar with the number popping out of it; a broken lock
lights the panel; a lost region flashes red.

## 5. First numbers, by a simple bot

A bot that plays every useful card unless it would push the alarm past
93, with the starter deck and the draw above, over 200 seeds: kiosk 51%
rooted, corporate host 3%, sysop root 1%. The chain's starter roots about 60% of kiosks and 4% of corporate
hosts, so the region breach starts in the same place; the run's picks
are meant to carry a corporate host.

## 6. Open

- Whether the sysop, retaking a region every turn on a corporate host, is
  a fair opponent or a treadmill.
- More region rules from the server (a slow modem caps programs, a
  honeypot eats the first one) and cards built for regions: spread to the
  next region, protect a held region, fight over the same lock.
- If the region breach stays, it replaces the chain or joins contracts
  behind a flag, and `carrier breach --sim` learns it.
