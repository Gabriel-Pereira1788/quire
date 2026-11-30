fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

### lint

```sh
[bundle exec] fastlane lint
```

SwiftLint: errors fail the lane, the baseline covers old warnings

### verify_project

```sh
[bundle exec] fastlane verify_project
```

Regenerate the Xcode project from project.yml and fail if the committed project.pbxproj is stale

### core

```sh
[bundle exec] fastlane core
```

Unit tests of the shared Swift package

### mac

```sh
[bundle exec] fastlane mac
```

macOS app tests

### ios

```sh
[bundle exec] fastlane ios
```

iOS and iPadOS app tests on a simulator (QUIRE_IOS_SIMULATOR overrides the device)

### ci

```sh
[bundle exec] fastlane ci
```

Everything a pull request must pass

### beta

```sh
[bundle exec] fastlane beta
```

Build the iOS app and upload it to TestFlight (needs QUIRE_TEAM_ID and an App Store Connect API key)

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
