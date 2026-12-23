# NetherNet implementation target: Bedrock 1.26.71

## Version target

- Minecraft Bedrock: 1.26.71
- Protocol: 2259
- Transport: NetherNet over WebRTC
- Protocol 2259 is shared with 1.26.70; the 1.26.71 stable changelog reports no packet changes.

## Implemented in this milestone

- NetherNetProtocol exposes the selected game and protocol versions.
- NetherNetDataFramer removes the 1-byte NetherNet data-channel frame header.
- Reliable channel fragments are reassembled in countdown order; malformed sequences and oversized messages are rejected.
- Unreliable channel frames must use header 0 and are not reassembled.
- Unit tests cover unfragmented messages, fragment reassembly, invalid ordering, unreliable-fragment rejection, and size limits.

## Required connection flow still missing

This is not yet a working Switch connection. A complete NetherNet host still needs:

1. A real WebRTC PeerConnection implementation configured for data channels only.
2. A signaling service implementing GET /v1/join and POST /v1/join/{networkId} with SDP offer/answer exchange.
3. Minecraft client identity assertion validation and a signed server identity assertion in the SDP answer.
4. Full ICE gathering and a reachable candidate for the iPhone host.
5. ReliableDataChannel and UnreliableDataChannel creation/acceptance and wiring to the Bedrock packet pipeline.
6. Bedrock login, encryption handshake, player authentication, packet processing, and session lifecycle.
7. An end-to-end test against an actual Switch running Bedrock 1.26.71.

The Mojang partner guide specifies HTTP SDP signaling, identity assertions, WebRTC data channels, and the one-byte framing protocol. UDP discovery alone does not complete the connection.

## Platform considerations

The iPhone app must remain active while hosting unless networking is moved to a separately hosted service. iOS local-network permissions and background execution restrictions must be handled. A normal iOS app cannot inject code into the Nintendo Switch Minecraft process; this project is a network-side host/bridge, not a Switch-side native client mod.

## References

- https://mojang.github.io/bedrock-protocol-docs/changelog/
- https://mojang.github.io/bedrock-protocol-docs/additional_docs/NetherNetOnboardingGuide.md
