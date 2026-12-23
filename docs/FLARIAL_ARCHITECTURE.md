# Flarial-style LAN Client Architecture

## Goal

Neverland Client runs on an iPhone. Minecraft Bedrock runs on a Nintendo Switch on the same Wi-Fi network. The Switch sees a Neverland entry in Minecraft's LAN games list, joins it, and then Neverland connects the player to the selected destination while providing client-side features where technically supported.

This is a LAN-host/client architecture, not a VPN and not transparent interception of another app's packets.

## Important distinction: a redirector is not Flarial

The MIT-licensed FlowLabsWorks/NetherNetProxy project is useful reference code for the current NetherNet era. It advertises remote NetherNet dedicated servers over LAN and sends a Bedrock Transfer packet after a minimal local handshake. The Switch then connects directly to the remote server with its own identity.

That approach is a useful compatibility baseline, but it is not equivalent to Flarial:
- Gameplay packets bypass the iPhone after the Transfer.
- The iPhone cannot modify gameplay packets or provide an in-game mod runtime after the redirect.
- The documented implementation targets reachable NetherNet dedicated servers, not arbitrary Realms or friends' worlds.
- It does not implement Flarial's Microsoft account sign-in, client-side mod system, or pack switching.

Neverland's intended full design is therefore:
1. A local LAN discovery/host service visible to the Switch.
2. A Bedrock-compatible local join handshake.
3. An authenticated upstream Bedrock client connection owned by Neverland.
4. A packet bridge between the Switch-side session and the upstream session.
5. A feature pipeline for supported HUD, gameplay QoL, and resource-pack features.
6. Session lifecycle handling for foreground/background transitions and reconnects.

The redirect-and-transfer mode may be offered separately as a simpler mode, but it must be labelled as a redirector and must not be presented as the full modded client.

## Current protocol facts to validate

- NetherNet is the current WebRTC-based transport direction for recent Bedrock releases.
- Current LAN discovery uses UDP port 7551 and encrypted discovery messages.
- The older public nethernet-spec repository describes an earlier protocol revision and must not be copied blindly.
- A maintained third-party NetherNetProxy implementation documents observations against Bedrock 26.60 and 26.70, including discovery version changes, reliable signaling packets, and a minimal Bedrock transfer handshake.
- The protocol is version-sensitive. Every packet sequence must be tested against the exact Minecraft version on the Switch before it is considered supported.

## iOS constraints

- Use a normal foreground iOS app with Network.framework / BSD sockets for local-network hosting where permitted; request Local Network privacy permission and explain its purpose.
- Do not use a packet-tunnel Network Extension as a shortcut for hosting a local listener.
- iOS may suspend the app when backgrounded. Background hosting needs a separately validated supported mode and cannot be promised by a normal foreground socket.
- A working iOS build requires an actual Xcode app target, signing, device installation, and local-network permission testing. The repository currently contains a Swift package foundation, not a finished signed app.

## Reuse and licensing

- Do not copy Flarial's proprietary app code or assets.
- Reuse third-party code only when its license permits it and preserve the required notices.
- FlowLabsWorks/NetherNetProxy is MIT-licensed. Its redirector implementation can be studied or adapted with its copyright and license notice retained. Its architecture alone does not provide Flarial's modded packet bridge.
- helix-bedrock/nethernet currently has additional noncommercial terms for its maintained fork. Do not vendor it into a distributable commercial product without reviewing those terms. Its README identifies the original go-nethernet portions separately as MIT.

## Implementation order

1. Create a real iOS app target and local-network permission flow.
2. Implement and test the current NetherNet LAN discovery codec for the target Bedrock version.
3. Implement a LAN host handshake sufficient for Switch discovery and connection.
4. Establish a verified upstream session and decide between redirect-only and full packet bridge modes.
5. Add Microsoft/Xbox authentication only through a supported, secure flow; never ask users to paste tokens into logs or source code.
6. Implement packet translation/forwarding and test against Switch + current Bedrock server versions.
7. Add resource-pack and HUD features only after the packet/session path is proven.
8. Build and sign an installable IPA and run real-device tests.

## Reference implementations and documentation

- Flarial App Store feature description: https://apps.apple.com/jp/app/flarial/id6828660105
- NetherNetProxy (MIT, redirect-and-transfer LAN proxy): https://github.com/FlowLabsWorks/NetherNetProxy
- NetherNetProxy implementation notes: https://github.com/FlowLabsWorks/NetherNetProxy/blob/main/docs/HOW-IT-WORKS.md
- Earlier reverse-engineered NetherNet notes (historical; not a current-version spec): https://github.com/df-mc/nethernet-spec
- Mojang NetherNet onboarding guide: https://mojang.github.io/bedrock-protocol-docs/guides/nether-net-onboarding-guide/
