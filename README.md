# Neverland Client

An original iOS Minecraft Bedrock client project, targeting a Nintendo Switch + iPhone LAN setup inspired by Flarial.

## Product target

- Minecraft Bedrock runs on Nintendo Switch.
- Neverland Client runs on iPhone.
- Both devices connect to the same Wi-Fi network.
- The Switch should discover Neverland as a LAN world.
- Neverland should connect to the selected Bedrock destination and provide supported client-side features.

## Current status

The repository currently contains:
- Swift package foundation and SwiftUI screens
- Native iOS app target (`project.yml` and `App/NeverlandApp.swift`)
- XcodeGen-based iOS Simulator build in CI
- Dark Neverland home screen
- Resource Pack Manager with iOS document picker
- Local import and persistence for `.mcpack`, `.mcaddon`, and `.zip` files
- ZIP archive inspection and Bedrock `manifest.json` metadata parsing
- Local selection state, share, and delete actions
- NetherNet /v1/join server metadata checker
- Initial LAN Bridge status screen and architecture plan
- Unit tests and GitHub Actions CI (Swift package tests + iOS Simulator build artifact)

**Current testable milestone:** the app builds for iOS Simulator, and the Network Test screen can send a real STUN UDP Binding Request and a single authenticated ICE connectivity check when supplied with a compatible peer's candidate and credentials. The simulator build is published as a GitHub Actions artifact. A physical-iPhone IPA still requires Apple signing assets as described in [iOS signing setup](docs/IOS_SIGNING.md).\n\n**The LAN bridge is not working yet.** The iPhone does not currently advertise a Minecraft-compatible LAN world, accept a Switch connection, authenticate to an upstream world, or forward game traffic. The server checker only reads metadata. Imported resource packs remain inside Neverland and are not applied to Minecraft.

## Architecture direction

See [Flarial-style LAN architecture](docs/FLARIAL_ARCHITECTURE.md). In particular, a simple LAN redirector is not equivalent to Flarial's modded client: after a Transfer packet, gameplay traffic bypasses the phone. Neverland's full target requires a local Bedrock host plus an authenticated upstream client and a packet bridge.

## Swift package

Run the core tests on a Mac with Swift 5.9 or later:

    swift test

See [Architecture](docs/ARCHITECTURE.md), [iOS UI integration](docs/IOS_SETUP.md), [Flarial-style LAN architecture](docs/FLARIAL_ARCHITECTURE.md), and [Roadmap](docs/ROADMAP.md).
