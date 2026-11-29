# Playtest: the region breach (2026-11-29)

## Build

The branch `claude/sweet-galileo-ezcr6z`. Build the Godot frontend, then
play the region breach. The recorded fight is a corporate host at seed 9:

```bash
godot/scripts/build.sh
```

```bash
godot --path godot/project -- --mode regions --seed 9 --role corporate
```

Click a card to pick it up: each region shows what it would do there.
Click a region to play it. END TURN lets the sysop play what it showed.
Without `--seed` and `--role` it plays a run: kiosk, corporate host,
sysop root, with a pick after each breach.

## What the recording shows

NETWORK is a DISK CACHE. A WORM grows there under a KEYLOGGER while the
sysop stacks a FIREWALL and then BLACK ICE on it. ACCOUNTS turns out to be
/VAR/LOG, SYSTEM an AIR GAP, so a quiet GHOST goes into SYSTEM. KILL -9
deletes the FIREWALL in ACCOUNTS. The sysop answers with KILL SESSION on
the WORM and ROTATE PASSWORDS on NETWORK. On the last turn PHISH steals
two FIREWALLs in NETWORK (the DISK CACHE makes it steal twice) and a
ROOTKIT goes into ACCOUNTS. The window closes with NETWORK and ACCOUNTS
held: ROOT.

## Questions

1. Can you tell what each region's rule does, and see it change your
   cards before you play them?
2. Does the sysop feel like a second player? Can you read its next moves
   and answer them?
3. Does each card feel different on the board?
4. Is any word on the screen still meaningless to you?
5. Is 6 turns with a 10-card deck the right length?
6. Is finding the sysop's traits fun? Is a surprise trait (BACKUP TAPES)
   fair, given the panel shows how many are hidden?
7. Is FINGERPRINT worth a card, or does holding regions give enough intel?

The hidden-rig recording is a corporate host at seed 7:

```bash
godot --path godot/project -- --mode regions --seed 7 --role corporate
```
