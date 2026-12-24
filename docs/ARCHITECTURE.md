# Neverland Client — Architecture

## Product goal

Build an original Minecraft Bedrock companion/client experience for iOS, inspired by the broad product model of proxy-based clients. Neverland must have its own implementation, branding, UI, and modules.

## Planned layers

1. **iOS app shell** — SwiftUI navigation, settings, profiles, file import, and user-facing controls.
2. **Client core** — module registry, configuration, profile management, and resource-pack metadata.
3. **Resource-pack pipeline** — import .mcpack, .mcaddon, and .zip files; validate archives and manifests; preserve originals; report unsupported or malformed packs.
4. **Bedrock transport layer** — transport selection, endpoint configuration, connection lifecycle, and protocol adapters.
5. **Proxy runtime** — a separately testable runtime implementing BedrockProxyRuntime. No concrete runtime is included yet.
6. **In-game features** — implement only features supported by documented Bedrock APIs, resource packs, behavior packs, or a verified integration.

## Transport direction

- Target NetherNet first. Current Bedrock documentation identifies NetherNet as the default transport for dedicated servers and describes it as WebRTC-based.
- Keep legacy RakNet isolated as a compatibility transport only. Do not build the primary client around it.
- Minecraft's network protocol is not a supported public API for end-user applications and may change between releases.
- The runtime must negotiate and validate the actual transport; a configuration model alone does not establish a working connection.

## iOS integration constraints

- A normal iOS app cannot inject code into Minecraft or freely inspect or modify another app's process.
- A normal app cannot assume it can remain active indefinitely in the background as a local server.
- Network Extension packet tunnels require the appropriate entitlement and an app extension target.
- Apple's Network Extension guidance says a packet tunnel provider is not intended to host a local network listener or proxy server. Therefore, do not treat a packet tunnel as a shortcut to a localhost Bedrock proxy.
- Per-app traffic routing on iOS has management restrictions. Any transparent interception design must be validated against Apple's current deployment requirements before implementation.
- Importing a pack into Neverland's sandbox does not automatically install or activate it in Minecraft.

## Implemented NetherNet discovery

The core includes a server capability probe for the documented `GET /v1/join` endpoint. It decodes the server metadata fields (name, protocol, version, level, player counts, and game type). The SwiftUI Server Check screen exposes this probe to the user.

This is only capability discovery. It does not create a WebRTC PeerConnection, authenticate a Minecraft player, exchange SDP, open data channels, or forward Bedrock packets.

## Current implementation boundary

The Go bridge in `Bridge/iosbridge` implements LAN discovery, NetherNet WebRTC signaling, Bedrock login/encryption through gophertunnel, upstream dialing, spawn negotiation, bidirectional packet relay, and resource-pack delivery. Home routes to the native bridge screen when the XCFramework is linked; the Swift-only advertisement screen remains only as a fallback for builds without the framework. A successful compile is not proof of a Switch join: device IPA build, Switch discovery/join, pack acceptance, and long-session stability still require physical-device validation. Switch-side code/HUD injection and a second Microsoft/Xbox login for the upstream are not implemented.

## References

- Bedrock protocol overview: https://minecraft.wiki/w/Bedrock_Edition_protocol
- Microsoft protocol support notice: https://learn.microsoft.com/en-us/minecraft/creator/documents/moreinfosources
- Apple Packet Tunnel Provider: https://developer.apple.com/documentation/networkextension/packet-tunnel-provider
- Apple Network Extension deployment: https://developer.apple.com/documentation/technotes/tn3134-network-extension-provider-deployment
- Apple packet tunnel use-case guidance: https://developer.apple.com/documentation/technotes/tn3120-expected-use-cases-for-network-extension-packet-tunnel-providers
