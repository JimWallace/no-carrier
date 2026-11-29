### Added

- **Each breach program has its own traffic on the NET panel.** A card
  names a `net` pattern in `breach.json` (scan, flood, handshake, download,
  inject, sniff, quiet, pivot), and the Godot NET panel plays it when the
  card runs: NMAP probes the ports one by one, BRUTE FORCE floods the wire
  with guesses, OVERFLOW sends a NOP sled and a return address, and so on.
  Louder cards make busier traffic, and a failed card ends in a red reset.
  `--mode breach --gallery net` shows every pattern live.
