# NetherNet implementation target: Bedrock 1.26.71

## Version target

- Minecraft Bedrock: 1.26.71
- Protocol: 2259
- Transport: NetherNet over WebRTC
- Protocol 2259 is shared with 1.26.70; the 1.26.71 stable changelog reports no packet changes.

## Implemented in source

- The Swift core contains a NetherNet data-channel framing implementation and unit tests for complete messages, reliable fragment reassembly, malformed fragment ordering, unreliable frames, and message-size limits.
- The Go bridge uses `go-nethernet/discovery` for UDP 7551 LAN discovery and NetherNet signaling.
- The Go bridge uses `gophertunnel` and `go-nethernet` to accept the Switch-side Bedrock connection over WebRTC.
- The bridge opens an upstream NetherNet session using the HTTP SDP offer/answer endpoint and STUN candidate gathering.
- Bedrock login, encryption, spawn negotiation, and decoded packet relay are delegated to gophertunnel.
- Imported `.mcpack`, single-pack `.zip`, and nested `.mcaddon` packs can be attached to the local listener and offered through the Bedrock resource-pack handshake.
- The bridge exposes start, stop, status, player count, and last-error functions to Swift.

## Remaining validation and constraints

The source has not yet been confirmed by a successful iOS build. The recent GitHub Actions jobs failed before runner allocation (runner ID 0 and no executed steps), so they did not compile the Go bridge or Swift app. No IPA artifact has been produced from these changes.

The outbound upstream dialer does not perform a second Microsoft/Xbox login. The Switch session is authenticated at the local listener, and its identity fields are forwarded in an offline-style upstream login. The upstream server must therefore allow offline/unauthenticated Bedrock login. An upstream requiring online Xbox authentication is not supported by this build.

The following still require successful CI and real-device verification:

1. Confirm gomobile can build the Go bridge for iOS and Xcode can link the generated XCFramework.
2. Confirm Switch LAN discovery and the WebRTC session negotiate successfully on the target network.
3. Confirm the upstream server accepts the offline-style login and the full packet relay remains stable.
4. Confirm imported packs are accepted and applied by Minecraft on Switch.
5. Verify reconnects, app foreground/background behavior, and long-running sessions on a physical iPhone and Switch.

## Platform considerations

Keep the iPhone app in the foreground while hosting. iOS may suspend networking when the app is backgrounded. A normal iOS app cannot inject code into the Nintendo Switch Minecraft process; this project is a network-side host/bridge, not a Switch-side native client mod.

## References

- https://mojang.github.io/bedrock-protocol-docs/changelog/
- https://mojang.github.io/bedrock-protocol-docs/additional_docs/NetherNetOnboardingGuide.md
