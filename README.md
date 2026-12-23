# Neverland Client

An original iOS client project for Minecraft Bedrock.

## Current status

The repository contains an early Swift foundation and SwiftUI screens:
- Module registry foundation
- Dark Neverland home screen
- Resource Pack Manager with iOS document picker
- Local import and persistence for .mcpack, .mcaddon, and .zip files
- Local enable/disable state, share, and delete actions
- Unit tests and GitHub Actions CI

**This is not yet a working Minecraft proxy or a finished installable iOS app.** The pack manager currently stores imported files inside Neverland. Its enabled state does not activate packs inside Minecraft. Minecraft handoff, archive inspection, manifest parsing, proxy networking, and in-game HUD integration are not implemented.

## Swift package

Run the core tests on a Mac with Swift 5.9 or later:

    swift test

See [Architecture](docs/ARCHITECTURE.md), [iOS UI integration](docs/IOS_SETUP.md), and [Roadmap](docs/ROADMAP.md).
