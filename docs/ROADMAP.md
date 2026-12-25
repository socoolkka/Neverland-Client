# Roadmap

## Foundation and iOS app
- [x] Swift package and SwiftUI app structure
- [x] Dark Neverland interface
- [x] iOS document picker and persistent resource-pack library
- [x] Manifest inspection and pack metadata
- [x] KSign unsigned-IPA workflow definition
- [ ] Verify a successful device build and IPA artifact

## Resource-pack pipeline
- [x] Import .mcpack, .mcaddon, and .zip archives
- [x] Store, select, disable, share, and delete imported packs
- [x] Parse .mcpack and single-pack .zip files for Bedrock delivery
- [x] Extract nested .mcpack files from .mcaddon archives
- [x] Attach enabled packs to the local Bedrock listener
- [x] Update pack selection while the bridge is running for new sessions
- [ ] Verify Minecraft on Switch accepts and applies delivered packs

## Switch NetherNet bridge
- [x] Target Bedrock 1.26.71 / protocol 2259
- [x] UDP 7551 LAN discovery through go-nethernet
- [x] NetherNet WebRTC signaling through go-nethernet
- [x] Bedrock listener and login handling through gophertunnel
- [x] Upstream NetherNet signaling client and STUN candidate gathering
- [x] Bedrock spawn negotiation and bidirectional packet relay in source
- [x] Start, stop, player-count, and error diagnostics
- [ ] Build and link the Go XCFramework successfully on a macOS runner
- [ ] Verify upstream server compatibility and offline-auth requirement
- [ ] Complete Switch-to-upstream end-to-end test on physical devices
- [ ] Verify reconnect and long-running session stability

## Client features
- [ ] Define supported module APIs
- [ ] Implement supported HUD and QoL modules
- [ ] Determine which features can be delivered through resource packs or network-side behavior
- [ ] No native Switch process injection is planned

## Current blocker
Private-repository Actions runs were blocked before a runner was allocated (account payments / spending limit, IPA run #54). The repository was made public on 2026-12-25 so standard macOS runners are free. A successful CI/IPA run, device install, and Switch end-to-end test are still required before treating the build milestones as complete.
