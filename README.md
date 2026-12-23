# Neverland Client

An original iOS companion/client project for Minecraft Bedrock.

## Current status

This repository contains the initial Swift core foundation:
- Basic module registry
- Resource-pack file type recognition for .mcpack, .mcaddon, and .zip
- Unit tests
- GitHub Actions workflow

**This is an early foundation, not a working Minecraft proxy or finished iOS app yet.** Minecraft connectivity, archive extraction, pack activation, and in-game HUD integration are not implemented.

## Development

Run the core tests on a Mac with Swift 5.9 or later:

    swift test

See [Architecture](docs/ARCHITECTURE.md) and [Roadmap](docs/ROADMAP.md).
