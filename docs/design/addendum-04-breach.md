# NO CARRIER — Addendum 04: The Breach

> Status: **prototype built** (`carrier breach`, and the Godot frontend's
> default mode). The maintainer's direction, 2026-11-28: cards are programs,
> not values; a server's defences come from what it is; the password is
> won by playing the mechanics well, not guessed; and the player decides
> when to stop. It follows addendum 03's code puzzle, which stays as
> `carrier crack`. **v2** (2026-11-29): each stage of the chain wants its
> own tools, the approach decides the aftermath, and owned neighbours open
> routes (§5 to §7). **Changed** (2026-11-29): the hand is discarded at
> the end of every turn, DROP is gone, the starter deck is 10 generic
> cards, and the Godot frontend plays a run with a pick after each breach.
> See "The breach: a whole new hand each turn, and a run" in
> `docs/design/decisions.md`, which wins where this addendum differs.

## 1. The idea

Breaking into a server is building an **attack chain**: a foothold, then
credentials, then a shell, then root. Each program (card) **needs** some
access and some properties of the server, and **gives** more access. What
you gain stays: access is the board.

**Every depth of the chain is an exit with a prize.** You can JACK OUT at
any time and keep the prize for the deepest depth you hold. Reach ROOT and
the machine is yours. Let the alarm fill and you lose everything not
banked. Deciding when to stop is the game.

## 2. Words

| Word | Meaning |
|---|---|
| Access | What you hold on this server: FOOTHOLD, FILES, HASHES, LOGIN, SHELL, ROOT |
| Depth | How far down the chain your deepest access is (1 to 4) |
| Property | Something true of the server: its OS, services, hash type, password policy, kernel |
| Hidden property | One you do not know until a program reveals it, or depends on it |
| Prize | What jacking out at a depth keeps |
| Banked | A prize kept even if the line is traced |
| Loud | A program's noise; each point adds to the alarm |

## 3. The server (generated)

`breach.json` holds the tables. A **role** (kiosk, corporate host, sysop
root) picks an **OS family**, some of that OS's **services**, and rolls a
**password policy** and a **kernel**:

| Property | Comes from | Decides |
|---|---|---|
| OS (PANES, LINNET, LUNARIS, CORTLAND) | the role's list | which credential and root programs work; its hash type |
| Services (FTP, SMB, TELNET, HTTP) | the OS, fewer on harder roles | where a foothold can start |
| Password policy (weak, strong) | the role's percent | whether DICTIONARY works. **Hidden** |
| Kernel (old, patched) | the role's percent | whether KERNEL EXPLOIT works. **Hidden** |
| Sysop speed | the role (`sysopEvery`) | how often the sysop acts |
| Owned neighbours (0 to 2) | the role's range, or `--owned` | BOTNET, PASSWORD REUSE, PIVOT, TRUST HOP |

**Difficulty is how the role rolls these:** fewer services, stronger
policies, patched kernels, a faster sysop. Later, contract stage and
ascension can push the same knobs.

A program that depends on a hidden property is a **gamble**: run it and you
find out. If the property is against it, it **fails**, costs its energy and
noise, and the property becomes known. NMAP reveals everything hidden.

## 4. The chain and the prizes

| Depth | Access | Prize | Banked |
|---|---|---|---|
| 1 | FOOTHOLD, FILES, HASHES | RECON: this server and its neighbours, scanned | yes |
| 2 | LOGIN | CREDENTIALS: a password that works across the org | no |
| 3 | SHELL | DATA: files to sell, or a card | no |
| 4 | ROOT | ROOT: the machine is yours; ends the breach | no |

Reaching ROOT ends the breach at once. Jacking out keeps the deeper of the
depth held and any banked prize: losing the foothold after RECON is banked
still keeps RECON.

## 5. Each stage wants its own tools

| Stage | How it is won | Programs |
|---|---|---|
| FOOTHOLD | a service tool for a service the server runs | FTP ANON, SMB NULL, TELNET, WEB SHELL |
| CREDENTIALS | **chip the password meter to 0**, or skip it socially | BRUTE FORCE, DICTIONARY, RAINBOW TABLE, KEYLOGGER, BOTNET; PHISH, PASSWORD REUSE |
| SHELL | **a combo**: a setup, then its payoff in the same turn | OVERFLOW then PAYLOAD (WEB SHELL skips it, loudly) |
| ROOT | the server's properties, trust, or waiting | SUDO MISUSE, TOKEN FORGE, KERNEL EXPLOIT; TRUST HOP; WAIT FOR ADMIN |

- **The password meter.** Its size comes from the hidden policy (weak 6,
  strong 18) and stays `??` until the policy is known. Each chipping
  program takes some off; at 0 the player has LOGIN. ROTATES PASSWORDS
  takes LOGIN and refills the meter.
- **Daemons** keep running in RAM (2 slots) instead of going to the
  discard: KEYLOGGER chips 2 a turn; WAIT FOR ADMIN gives ROOT after 3
  turns, or unloads if its access is gone by then. A full RAM refuses
  another.
- **Owned neighbours** are a number per server in the prototype (not yet a
  network map). BOTNET chips 3 per neighbour; PASSWORD REUSE gives LOGIN;
  PIVOT halves this turn's noise; TRUST HOP gives ROOT from a SHELL.

## 6. The approach decides the aftermath

On ROOT or JACK OUT the overlay says what the approach left behind:

| Approach | When | Aftermath (for runs, later) |
|---|---|---|
| Quiet | alarm under 35 | a backdoor: come back for free |
| Loud | alarm 70 or more | the org is on watch: its next server is harder |
| Social | LOGIN came from PHISH or PASSWORD REUSE | the password works across the org |

The thresholds are `aftermath` in `breach.json`. Nothing reads the
aftermath yet: the run (M8) will.

## 7. The sysop

The sysop always shows its next move and when it comes. Deeper access
**wakes** harsher moves (`minDepth`): reaching a new depth switches its plan
to a move that depth woke, **with its clock still running**, so going
deeper never dodges a move that is due. A patch reveals nothing the player
did not already know.

| Move | From depth | Does |
|---|---|---|
| WATCHES | 0 | alarm +2 |
| TRACES THE LINE | 1 | alarm +15 |
| CLOSES A PORT | 1 | takes FOOTHOLD |
| ROTATES PASSWORDS | 2 | takes LOGIN, refills the password meter |
| KILLS YOUR SESSION | 3 | takes SHELL |
| PATCHES THE KERNEL | 3 | an old kernel becomes patched |

## 8. A turn

Draw back up to 5 (the hand is kept), 3 energy. Run programs, drop cards
you cannot use (1 energy), then END TURN: daemons run, a setup expires, the
sysop's clock moves, and on its turn it acts. JACK OUT whenever you like.

## 9. The starter programs (20 programs, 23 cards)

Each explains itself in ten words or fewer (built from its data):

| Program | Cost | Loud | Needs | Does |
|---|---|---|---|---|
| NMAP | 1 | 1 | — | reveals hidden properties |
| FTP ANON | 1 | 1 | FTP | FOOTHOLD, FILES |
| SMB NULL | 1 | 2 | SMB | FOOTHOLD, HASHES |
| TELNET | 1 | 0 | TELNET | FOOTHOLD |
| WEB SHELL | 2 | 5 | HTTP | FOOTHOLD, SHELL |
| BRUTE FORCE (x2) | 1 | 2 | FOOTHOLD | password -3 |
| DICTIONARY | 1 | 1 | FOOTHOLD, WEAK POLICY | password -10 |
| RAINBOW TABLE | 1 | 1 | HASHES, LM HASH | password -8 |
| KEYLOGGER | 2 | 0 | FOOTHOLD | daemon: password -2 a turn |
| BOTNET | 1 | 1 | FOOTHOLD, an owned neighbour | password -3 per neighbour |
| PHISH | 3 | 0 | FOOTHOLD | LOGIN (social) |
| PASSWORD REUSE | 1 | 0 | FOOTHOLD, an owned neighbour | LOGIN (social) |
| OVERFLOW (x2) | 1 | 1 | LOGIN | sets up PAYLOAD this turn |
| PAYLOAD (x2) | 1 | 1 | LOGIN, a setup | SHELL |
| PIVOT | 0 | 0 | an owned neighbour | halves this turn's noise |
| SUDO MISUSE | 1 | 1 | SHELL, LINNET or LUNARIS | ROOT |
| KERNEL EXPLOIT | 2 | 6 | SHELL, OLD KERNEL | ROOT |
| TOKEN FORGE | 2 | 3 | SHELL, CORTLAND or PANES | ROOT |
| TRUST HOP | 1 | 0 | SHELL, an owned neighbour | ROOT |
| WAIT FOR ADMIN | 1 | 0 | SHELL | daemon: ROOT after 3 turns |

The starter holds every route so the sim can measure them; a run would
start with a few and earn the rest.

## 10. Tuning by sim

`carrier breach --role R [--owned N] --sim N` plays N breaches per stopping
rule. With the bundled numbers (loud 7 alarm a point, TRACES +15, the
sysop acting every turn on corporate and root, every 2 on a kiosk), 2000
runs, seed 7:

| Server | Never stop: root / traced | Root unless alarm 70%: root / traced | Stop at DATA: kept DATA |
|---|---|---|---|
| KIOSK | 67% / 32% | 47% / 1% | 90% |
| CORPORATE HOST | 26% / 73% | 18% / 1% | 45% |
| SYSOP ROOT | 16% / 83% | 11% / 0% | 26% |
| CORPORATE, 0 owned | 18% / 81% | 11% / 3% | 38% |
| CORPORATE, 2 owned | 31% / 68% | 21% / 0% | 49% |

v1 (one route per stage) gave the kiosk 94% root and the corporate host
43%: the password meter and the combo make each stage take longer, and
the sysop gets more turns. Owned neighbours nearly double the chance of
root. The bot is simple (it plays the deepest program it can); a player
who plans a combo or a daemon should do better, which is the point.

## 11. Open: card design

- **Clogging.** A kept hand fills with programs whose access is not there
  yet. Dropping costs energy; is that enough?
- **Rewards.** Which programs a run starts with, and which it earns.
- **Upgrades.** A duplicate improving a program instead of adding a copy.
- **The prizes and aftermath in a run.** What CREDENTIALS, DATA and ROOT
  buy, and how a backdoor, a watched org and a reused password carry to the
  next server.
- **The network.** Owned neighbours as a number stand in for a map;
  whether the map comes back is a later talk.

## 12. The two rigs

The maintainer's answers, 2026-11-29. The player's rig is top left, the
server's top right.

- **The player's rig is the relic bar.** It is one rig, the same for every
  mode: each part shows the number it stands for (`breach.json`, `rig`),
  and its expansion slots hold relics. A part changes a number; a relic
  changes a rule.

  | Slot | Starting part | Shows |
  |---|---|---|
  | CPU | M486DX2/66 | energy |
  | RAM | 8 MB | daemon slots |
  | CACHE | 64K | hand size |
  | MODEM | 2400 BAUD | nothing: loudness belongs to programs |
  | DISK | 40 MB | drop cost |
  | 2 expansion slots | empty | relics |

- **Loudness is a side effect of programs** (BRUTE FORCE is loud,
  TELNET is quiet), not of a rig part. How it scales is a tuning question
  for later.
- **The server's hardware explains; it changes no rule yet.** Its org,
  host, CPU, RAM and line are drawn from the shared tables (`orgs.json`,
  `os_families.json`) and the role's lists (`serverRig`), from their own
  child seed, so no draw of the breach moves. Each panel line ends with
  what it does to this breach: `TOKEN FORGE`, `PASSWORD 6 OR 18`,
  `NO TRUST`.
- **The server reveals itself as the player goes deeper.** HOST and LINE
  show from the start (the dial-up), CPU at a foothold, RAM at LOGIN, the
  org at a shell (`serverRig.reveal`). What was learned stays learned when
  access is lost. The hidden policy and kernel stay `??` until revealed,
  as before. In Godot each new line types itself out behind a console
  cursor.

## 13. Where it lives

Its own engine (`CarrierCore/Breach`), content (`breach.json`), bot and sim
(`CarrierSim`), terminal command and Godot screens. The fight, the
contract and the crack are untouched. No mechanic flags yet: it is a
standalone prototype outside `RuleSet`. When it joins contracts, the
breach replaces the node fight behind a flag, and JACK OUT, GHOST and
CLAIM map onto the prize ladder.
