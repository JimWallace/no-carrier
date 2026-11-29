# Playtest: making card impact visible (to fill in)

The changes are in `docs/design/decisions.md`, "Making card impact
visible". The readouts, flavor lines, previews and files are always on.
The three experiments need `--flag`.

## What to run

The presentation alone, with the normal rules:

```bash
swift run carrier fight --seed 11
```

With all three experiments on, in a contract:

```bash
swift run carrier play --flag machineStatus=on --flag accounts=on --flag services=on
```

The starter deck holds none of the cards the experiments touch, so a quick
fight needs a copy of the content with another starter deck. Copy the
content folder:

```bash
cp -r Sources/CarrierContent/Content /tmp/carrier-demo
```

In `/tmp/carrier-demo/tuning.json`, set `starterDeck` to this list:

```json
["brute", "brute", "phish", "phish", "overflow", "overflow", "forkbomb", "proxy", "proxy", "probe"]
```

Then play the fight from the video (try OVERFLOW, BRUTE, OVERFLOW, PROBE,
END, PHISH, LS, BRUTE):

```bash
swift run carrier fight --seed 11 --content /tmp/carrier-demo --flag machineStatus=on --flag accounts=on --flag services=on
```

A terminal 80 columns wide shows the card panel beside the fight.

## Questions

1. **Can you now tell what each card did to the machine?** Which of the
   four helped most: the layer words, the flavor lines, the preview, or
   the files?
2. Does the preview (`FW 10>4`) make the turn a sum you solve rather than
   a choice? It shows the answer before you commit.
3. **CORE DUMP and LOAD 99%:** did you play cards in a new order to use
   them?
4. **Accounts:** was PHISH worth playing for the account, given it is
   resisted on some machines?
5. **Ports:** did waiting for a port feel like a puzzle or a tax? Does
   OVERFLOW need a reward for an open port, not only the refusal?
6. Is the log too busy now?

## What felt wrong

## Decisions

## Replays
