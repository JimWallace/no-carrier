### Added

- **A macOS app.** The Godot frontend's macOS CI job now exports a
  self-contained `NO CARRIER.app` (universal, macOS 14 and later, signed ad
  hoc), smoke-tests it, and uploads it as the `no-carrier-macos-app`
  artifact. A playtester no longer needs to install Godot.
- **An iOS Xcode project.** A new `ios` CI job builds the extension for
  iPhone and iPad (iOS 17 and later, `godot/scripts/build-ios.sh`),
  exports an Xcode project, checks that it builds unsigned, and uploads it
  as `no-carrier-ios-xcode`. A playtester signs it with their own Apple ID
  in Xcode and runs it on their phone.
