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
- [ ] Local Network privacy permission and device validation

## Milestone 2 — Resource Pack processing
- [ ] Safe archive validation and extraction
- [ ] Read and validate manifest.json
- [ ] Display pack name, description, UUID, and icon
- [ ] Handle archives containing multiple packs
- [ ] Supported Minecraft handoff/import workflow
- [ ] Verify actual in-game activation

## Milestone 3 — Flarial-style LAN bridge
- [x] Define Bedrock endpoint and transport configuration models
- [x] Add a runtime lifecycle contract
- [x] Set NetherNet as the preferred transport
- [x] Implement documented GET /v1/join capability probe
- [x] Decode and validate server metadata
- [x] Add Switch + iPhone LAN Bridge status screen
- [x] Document the difference between redirect-only and full client bridge architectures
- [ ] Implement current NetherNet LAN discovery on UDP 7551
- [ ] Verify discovery packet versions against current Switch Bedrock
- [ ] Implement the local Bedrock join handshake
- [x] Track NetherNet signaling sessions, offers, answers, candidates, and errors\n- [ ] Implement ICE-lite/STUN connectivity checks and UDP socket lifecycle\n- [ ] Implement authenticated upstream NetherNet connection
- [ ] Implement Switch-to-upstream packet bridging
- [ ] Add reconnect, timeout, and connection diagnostics
- [ ] Verify with a physical Switch and current Minecraft versions

## Milestone 4 — Client features
- [ ] Define supported module APIs
- [ ] Implement HUD and supported QoL modules
- [ ] Connect resource-pack switching to a live session
- [ ] Verify which features can be implemented without unsupported game modification

## Milestone 5 — iOS integration and release
- [ ] Choose and implement the native iOS networking runtime
- [ ] Create the Xcode app target
- [ ] Verify required Apple capabilities and signing
- [ ] Test foreground/background lifecycle on iPhone
- [ ] Build and sign an installable IPA
- [ ] Complete end-to-end Switch device testing
