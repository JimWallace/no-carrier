# NO CARRIER — Addendum 04: The Breach

> Status: **prototype built** (`carrier breach`, and the Godot frontend's
> default mode). The maintainer's direction, 2026-11-28: cards are programs,
> not values; a server's defences come from what it is; the password is
> won by playing the mechanics well, not guessed; and the player decides
> when to stop. It follows addendum 03's code puzzle, which stays as
> `carrier crack`.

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

Reaching ROOT ends the breach at once.

## 5. The sysop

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
| ROTATES PASSWORDS | 2 | takes LOGIN |
| KILLS YOUR SESSION | 3 | takes SHELL |
| PATCHES THE KERNEL | 3 | an old kernel becomes patched |

## 6. A turn

Draw back up to 5 (the hand is kept), 3 energy. Run programs, drop cards
you cannot use (1 energy), then END TURN: the sysop's clock moves, and on
its turn it acts. JACK OUT whenever you like.

## 7. The starter programs

Each explains itself in ten words or fewer (built from its data):

| Program | Cost | Loud | Needs | Gives |
|---|---|---|---|---|
| NMAP | 1 | 1 | — | reveals hidden properties |
| FTP ANON | 1 | 1 | FTP | FOOTHOLD, FILES |
| SMB NULL | 1 | 2 | SMB | FOOTHOLD, HASHES |
| TELNET | 1 | 0 | TELNET | FOOTHOLD |
| WEB SHELL | 2 | 5 | HTTP | FOOTHOLD, SHELL |
| SHADOW DUMP | 1 | 1 | FILES, LINNET or LUNARIS | HASHES |
| DICTIONARY | 1 | 2 | HASHES, WEAK POLICY | LOGIN |
| PASS THE HASH | 1 | 1 | HASHES, LM HASH | LOGIN |
| PHISH | 3 | 0 | FOOTHOLD | LOGIN |
| REMOTE LOGIN (x2) | 1 | 1 | LOGIN | SHELL |
| SUDO MISUSE | 1 | 1 | SHELL, LINNET or LUNARIS | ROOT |
| KERNEL EXPLOIT | 2 | 6 | SHELL, OLD KERNEL | ROOT |
| TOKEN FORGE | 2 | 3 | SHELL, CORTLAND or PANES | ROOT |

## 8. Tuning by sim

`carrier breach --role R --sim N` plays N breaches per stopping rule. With
the bundled numbers (loud 7 alarm a point, TRACES +15, the sysop acting
every turn on corporate and root, every 2 on a kiosk), 2000 runs:

| Role | Never stop: root / traced | Root unless alarm 70%: root / traced | Stop at DATA: kept |
|---|---|---|---|
| KIOSK | 94% / 5% | 77% / 1% | 97% |
| CORPORATE HOST | 43% / 56% | 29% / 4% | 56% |
| SYSOP ROOT | 19% / 80% | 14% / 4% | 23% |

On the corporate host, pushing on is a coin flip between root and losing
the haul, while jacking out at 70% alarm almost never loses it: stopping is
a real decision. The sysop root is harsh: a boss, or too hard; the card
talk decides. The kiosk is a soft first server. Before the bot learned to drop
programs it could not use yet, it failed to get a foothold a fifth of the
time: a kept hand clogs, which is a card-design question (§9).

## 9. Open: card design

The next conversation (the maintainer's request). Questions it starts from:

- **Clogging.** A kept hand fills with programs whose access is not there
  yet. Is dropping enough, or should programs wait somewhere else?
- **Rewards.** Programs that open new routes, that make a route quieter, or
  that bank a prize early.
- **Daemons.** Programs that keep running (a keylogger that gives LOGIN in
  two turns).
- **Upgrades.** A duplicate improving a program instead of adding a copy.
- **The prizes in a run.** What CREDENTIALS, DATA and ROOT buy, and how
  credentials carry to the next server of the same org.

## 10. Where it lives

Its own engine (`CarrierCore/Breach`), content (`breach.json`), bot and sim
(`CarrierSim`), terminal command and Godot screens. The fight, the
contract and the crack are untouched. No mechanic flags yet: it is a
standalone prototype outside `RuleSet`. When it joins contracts, the
breach replaces the node fight behind a flag, and JACK OUT, GHOST and
CLAIM map onto the prize ladder.
