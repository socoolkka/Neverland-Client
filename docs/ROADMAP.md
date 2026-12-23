# Roadmap

## Milestone 0 — Foundation
- [x] Swift package structure
- [x] Basic module registry
- [x] Resource-pack file type recognition
- [x] Unit tests
- [ ] Run CI and verify tests

## Milestone 1 — iOS UI foundation
- [x] SwiftUI home screen
- [x] Dark Neverland theme
- [x] Resource Pack Manager screen
- [x] iOS document picker for pack files
- [x] Local pack library persistence
- [x] Enable/disable local library state
- [x] Share and delete imported files
- [ ] Xcode iOS app target and signed device build

## Milestone 2 — Resource Pack processing
- [ ] Safe archive validation and extraction
- [ ] Read and validate manifest.json
- [ ] Display pack name, description, UUID, and icon
- [ ] Handle archives containing multiple packs
- [ ] Supported Minecraft handoff/import workflow
- [ ] Verify actual in-game activation

## Milestone 3 — Bedrock proxy foundation
- [x] Define endpoint and transport configuration models
- [x] Add a runtime lifecycle contract
- [x] Set NetherNet as the preferred transport
- [x] Implement documented GET /v1/join capability probe
- [x] Decode and validate server metadata
- [x] Add server-check screen
- [x] Document iOS Network Extension constraints
- [ ] Implement NetherNet/WebRTC signalling
- [ ] Implement authenticated transport establishment
- [ ] Add packet/session forwarding
- [ ] Add reconnect, timeout, and connection diagnostics
- [ ] Verify against the current Minecraft iOS client and server versions

## Milestone 4 — iOS integration
- [ ] Choose a supported integration architecture
- [ ] Create the required app and extension targets, if applicable
- [ ] Verify required Apple entitlements and distribution eligibility
- [ ] Test foreground/background lifecycle on iPhone

## Milestone 5 — Verified in-game features
- [ ] Implement features through supported APIs or verified integration
- [ ] Device testing on iPhone
- [ ] Release and signing workflow
