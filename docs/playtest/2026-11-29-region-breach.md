# Playtest: the region breach (2026-11-29)

## Build

The branch `claude/sweet-galileo-ezcr6z`. Build the Godot frontend, then
play the region breach. The recorded fight is the kiosk at seed 2:

```bash
godot/scripts/build.sh
```

```bash
godot --path godot/project -- --mode regions --seed 2 --role kiosk
```

Without `--seed` and `--role` it plays a run: kiosk, corporate host,
sysop root, with a pick after each breach.

## What the recording shows

Turn 1 takes NETWORK with PORT KNOCK. Turn 2 breaks SYSTEM with OVERFLOW
then PAYLOAD and ACCOUNTS with BRUTE FORCE; the sysop kills the session
and SYSTEM is lost. Turns 3 and 5 retake SYSTEM, and the sysop kills it
each time. The window closes with NETWORK and ACCOUNTS held: ROOT, at
alarm 84.

## What felt wrong (Claude, from the bot runs)

- On a corporate host the sysop acts every turn, and from the starter
  deck the bot never roots one. It may feel like a treadmill.
- The four region cards (WORM, ROOTKIT, PRIV ESC, ZERO DAY) are far too
  strong: with them a corporate host goes from 3% to 75%.

## Questions

1. Does choosing which two regions to fight for make a turn a real choice?
2. Does each card's hit read clearly on the lock bars?
3. Is the sysop retaking a region a fair opponent, or a chore?
4. Are 6 turns and an alarm of 100 the right clock and budget together?
5. Which play style shows up: rush two locks, or hold and rebuild?
6. Do WORM, ROOTKIT, PRIV ESC and ZERO DAY each feel like a different
   plan? Which would you build a deck around?

To try them from the start of a run:

```bash
godot --path godot/project -- --mode regions --seed 49 --role corporate --deck port-knock,port-knock,brute-force,brute-force,overflow,payload,worm,rootkit,priv-esc,zero-day
```
