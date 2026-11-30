### Changed

- **Faster Godot CI.** The Godot workflow caches the SwiftGodot checkout and
  the extension's build directory, keyed on the SwiftGodot pin, the Swift
  version and (on macOS) Xcode. A run that reuses the cache rebuilds only
  the game's own targets instead of SwiftGodot.
