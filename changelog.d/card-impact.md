### Added

- **The fight shows what cards do to the machine.** Each layer says what its HP stands for (`OPEN 79,21`, `USER billing`, `ROOT`), each card prints a flavor line, the hand previews each card (`FW 10>4`), files come into view as layers fall, and `LS` lists them.
- **Three experiment flags:** `machineStatus` (cards leave statuses such as CORE DUMP), `accounts` (PHISH and DICTIONARY take user accounts that help against AUTH) and `services` (OVERFLOW, STACK SMASH and INJECT wait for an open port). `carrier fight` now takes `--flag`.

### Fixed

- **The 80-column screen no longer leaves stale text** at the end of a panel line that got shorter.
