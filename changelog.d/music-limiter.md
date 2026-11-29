### Fixed

- **The soundtrack no longer clips.** Its peaks stay at -1 dB: the 3 dB
  lift moved from the Music bus volume, which Godot applies after the
  limiter, into the limiter itself.
