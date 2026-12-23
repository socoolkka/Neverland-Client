# Nintendo Switch NetherNet bridge

## Supported target

- Minecraft Bedrock stable: 1.26.71
- Protocol: 2259
- iPhone and Nintendo Switch must be on the same Wi-Fi network.
- The upstream server must expose the NetherNet HTTP signaling endpoint at /v1/join and accept Bedrock 1.26.71.

## Runtime architecture

The iOS app embeds the Go bridge as an iOS XCFramework. The bridge uses:

- gophertunnel for Bedrock login, encryption, game-data exchange, spawning, packet decoding and packet forwarding.
- go-nethernet for WebRTC data channels and LAN signaling.
- go-nethernet/discovery on UDP 7551 to advertise the world to nearby Bedrock clients.
- go-nethernet/endpoint.NewClient to connect to the configured upstream NetherNet server.

When a Switch client joins the LAN world, the bridge forwards the client's Bedrock identity data to the upstream connection, completes both sides' spawn sequence, and relays packets in both directions. The upstream server remains responsible for the world and gameplay.

## Build

The GitHub Actions workflows install Go 1.25 and gomobile, build Vendor/NeverlandBridge.xcframework, then link it into the iOS app. The KSign workflow packages the resulting device app as an unsigned IPA.

## Use

1. Install the IPA signed by KSign.
2. Keep the iPhone and Switch on the same Wi-Fi.
3. In Neverland, open LAN Bridge.
4. Enter the upstream server's base URL (HTTP or HTTPS) that serves /v1/join.
5. Start Switch Bridge and keep Neverland in the foreground.
6. On Switch, open Minecraft's Friends/LAN list and select the advertised Neverland world.

The upstream URL is the NetherNet server address, not a normal RakNet-only Bedrock host address. A server that only exposes UDP RakNet cannot be used as this upstream.

## iOS limits

iOS can suspend network activity when the app is backgrounded. Keep the app open while playing. Local resource-pack files imported into Neverland are not automatically injected into the Switch game. The bridge forwards packs supplied by the upstream server; local pack injection and Switch-side code mods are separate features and are not claimed as implemented.

## Validation

A successful CI build proves the framework and app compile. A successful Go test run validates URL handling and the bridge package build. Actual Switch joining still requires an end-to-end test on a physical Switch and a compatible upstream server.
