### Added

- **The breach shows two rigs.** The player's parts each show the number
  they stand for, with two empty relic slots. The server's org, host, CPU,
  RAM and line reveal as the player goes deeper. The terminal shows the
  host.
- **The breach screen feels alive.** A light CRT overlay (thin scan lines,
  a faint glow, a slow roll bar; `--no-crt` turns it off), the player's
  terminal and the server's syslog scrolling beside the chain, and a NET
  panel with packets, load and a hex stream. The feeds name the server's
  known services, react to each program and to the sysop (in red), and
  quicken as the alarm climbs; they are seeded from the breach, so a
  recording repeats.
- **Cards hit hard.** A card lifts and glows under the mouse; played, it
  snaps to what it hits, with a ring, a burst of code, a screen kick sized
  to the card and a beat of hit-stop, and the result pops out where it
  landed. A refused card shakes and says why at once.
- **A soundtrack in the Godot frontend.** Ambient synth music composed
  from the player's rig and synthesized live. It follows the breach, the
  crack, the contract map and the fight: stress lifts the tempo and adds
  drive, depth adds layers, and root, a trace and jacking out each end it.
  `music.json` holds the choices and curves. `--no-music` turns it off;
  M mutes it.
