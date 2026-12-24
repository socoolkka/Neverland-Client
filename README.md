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
- The current upstream dialer does not perform a second Microsoft/Xbox login. The upstream server must allow offline/unauthenticated Bedrock login; the incoming Switch session is authenticated locally and its player identity fields are forwarded, but its Microsoft login token is not transferable.
- Keep Neverland in the foreground while playing; iOS may suspend networking when the app is backgrounded.

## Important limits

A successful build is not proof of a successful Switch join. The final validation still requires a physical Switch and a compatible upstream server.

Enabled .mcpack and single-pack .zip files are delivered to new Switch sessions through the Bedrock resource-pack handshake. .mcaddon archives are unpacked and their nested .mcpack files are delivered individually. Packs selected before bridge startup are loaded automatically; changing selection while the bridge is running updates the active listener for new sessions. The Switch may still ask the player to accept/download the packs. This does not install packs globally on the Switch. Switch-side code mods and HUD injection are not implemented.

## Development checks

- Swift: swift test
- Go bridge: cd Bridge/iosbridge && go test ./...
- iOS device build: GitHub Actions → Build unsigned IPA for KSign
- Native bridge design: docs/SWITCH_NETHERNET_BRIDGE.md
