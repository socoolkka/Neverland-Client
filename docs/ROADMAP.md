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

## Milestone 3 — Bedrock integration research
- [ ] Verify current Bedrock networking requirements
- [ ] Prototype connection handling separately from the app UI
- [ ] Test iOS foreground/background lifecycle
- [ ] Document what can and cannot be supported

## Milestone 4 — Verified in-game features
- [ ] Implement features through supported APIs or verified integration
- [ ] Device testing on iPhone
- [ ] Release and signing workflow
