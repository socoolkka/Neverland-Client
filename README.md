# Neverland Client

An original iOS companion bridge for Minecraft Bedrock on Nintendo Switch.

## Target setup

- Minecraft Bedrock runs on Nintendo Switch.
- Neverland Client runs on iPhone.
- Both devices use the same Wi-Fi network.
- Neverland advertises a NetherNet LAN world and forwards Switch gameplay sessions to a compatible upstream Bedrock server.

## Native bridge implementation

The iOS app embeds a Go bridge built as an XCFramework by GitHub Actions.

- gophertunnel handles Bedrock login, encryption, spawn negotiation and packet forwarding.
- go-nethernet provides WebRTC data channels and LAN signaling.
- go-nethernet/discovery advertises the world on UDP 7551.
- Incoming Switch sessions are connected to the configured upstream NetherNet endpoint.

The target is Minecraft Bedrock 1.26.71, protocol 2259. This hotfix uses the same protocol number as 1.26.70 and reports no packet changes.

## iPhone build

The KSign workflow builds the Go iOS framework, links it into the app, and packages an unsigned device IPA. Import that IPA into KSign and sign it with a certificate/profile valid for the device.

## LAN bridge requirements

- Keep the iPhone and Switch on the same Wi-Fi.
- The upstream destination must support NetherNet HTTP signaling at /v1/join. A RakNet-only server is not a compatible upstream.
- Keep Neverland in the foreground while playing; iOS may suspend networking when the app is backgrounded.

## Important limits

A successful build is not proof of a successful Switch join. The final validation still requires a physical Switch and a compatible upstream server.

Imported resource-pack files are currently stored and managed by Neverland. They are not automatically injected into the Switch game. Switch-side code mods and HUD injection are not implemented.

## Development checks

- Swift: swift test
- Go bridge: cd Bridge/iosbridge && go test ./...
- iOS device build: GitHub Actions → Build unsigned IPA for KSign
- Native bridge design: docs/SWITCH_NETHERNET_BRIDGE.md
