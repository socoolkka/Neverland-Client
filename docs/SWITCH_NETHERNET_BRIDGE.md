# Nintendo Switch NetherNet bridge

## Target

- Minecraft Bedrock 1.26.71
- Protocol 2259
- iPhone and Nintendo Switch on the same Wi-Fi network
- A compatible upstream NetherNet HTTP signaling server at `/v1/join`

## Runtime

The iOS app embeds a Go bridge built as `NeverlandBridge.xcframework`.

- `go-nethernet/discovery` advertises the local world on UDP 7551 and handles NetherNet LAN signaling.
- `gophertunnel` accepts the Switch Bedrock session, handles the Bedrock login/encryption/spawn sequence, and exposes decoded packets.
- `go-nethernet/endpoint` negotiates the outbound WebRTC connection with the upstream server. STUN candidate gathering is configured.
- The bridge creates a second Bedrock connection and relays packets in both directions.
- Enabled resource packs are parsed and attached to the local listener. `.mcaddon` files are unpacked into their nested `.mcpack` archives, which are offered through the normal Bedrock resource-pack handshake.

The upstream server remains responsible for the world and gameplay. Neverland is the local NetherNet host and protocol bridge.

## Upstream authentication constraint

The Switch connection is authenticated by the local gophertunnel listener. The current outbound dialer does not perform a separate Microsoft/Xbox login. It forwards the authenticated Switch player's identity fields in an offline-style upstream login. Therefore, the upstream server must allow offline/unauthenticated Bedrock login. This is not equivalent to forwarding the player's Microsoft authentication token, and an upstream server that requires online Xbox authentication will reject the connection.

The upstream must also support NetherNet HTTP signaling and protocol 2259. A RakNet-only Bedrock server is not a compatible upstream.

## Build and install

GitHub Actions installs Go 1.25 and gomobile, builds the Go framework, generates the Xcode project, and packages an unsigned device IPA. Import the resulting IPA into KSign and sign it for the target iPhone.

## Use

1. Install the IPA signed by KSign.
2. Import resource packs in Neverland and enable the packs to use.
3. Keep the iPhone and Switch on the same Wi-Fi.
4. Open LAN Bridge and enter the upstream server base URL.
5. Start Switch Bridge and keep Neverland in the foreground.
6. On Switch, open Minecraft's Friends/LAN list and select the advertised Neverland world.
7. Accept the resource-pack prompt if Minecraft displays one.

Pack selection changes while the bridge is running update the listener for new sessions. Existing sessions do not receive pack changes retroactively.

## Limits and validation

The source code now contains the discovery, WebRTC signaling, Bedrock proxy, resource-pack delivery, and diagnostics paths. However, a successful source edit is not proof that the Go framework and iOS app compile. The latest GitHub Actions jobs have failed before a runner was allocated, so the current source changes have not been built into a verified IPA.

Actual Switch joining, pack acceptance, and gameplay still require a successful device build and an end-to-end test on a physical Switch with a compatible upstream server. Keep Neverland in the foreground because iOS may suspend network hosting in the background.

Switch-side code mods and HUD injection are not implemented. This app is a network-side bridge, not a native Switch process mod.
