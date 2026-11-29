### Added

- **The engine can say what cards do to the machine.** CarrierCore now gives each layer words for what its HP stands for (`OPEN 79,21`, `USER billing`, `ROOT`), a flavor line for each card, a preview of what a card would do (`FW 10>4`), the files in view, and the changes after each action. The Godot screens do not show them yet.
- **Three experiment flags:** `machineStatus` (cards leave statuses such as CORE DUMP), `accounts` (PHISH and DICTIONARY take user accounts that help against AUTH) and `services` (OVERFLOW, STACK SMASH and INJECT wait for an open port).
