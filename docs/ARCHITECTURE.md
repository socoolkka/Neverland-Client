# Neverland Client — Architecture

## Product goal

Build an original Minecraft Bedrock companion/client experience for iOS, inspired by the broad product model of proxy-based clients. Neverland must have its own implementation, branding, UI, and modules.

## Planned layers

1. **iOS app shell** — SwiftUI navigation, settings, profiles, file import, and user-facing controls.
2. **Client core** — module registry, configuration, profile management, and resource-pack metadata.
3. **Resource-pack pipeline** — import .mcpack, .mcaddon, and .zip files; validate archives and manifests; preserve originals; report unsupported or malformed packs.
4. **Bedrock integration** — investigate supported iOS integration and networking options. Keep this behind interfaces until protocol and platform constraints are verified.
5. **In-game features** — implement only features supported by documented Bedrock APIs, resource packs, behavior packs, or a verified proxy integration.

## Important platform constraints

- A normal iOS app cannot inject a DLL into Minecraft or freely inspect or modify another app's process.
- An iOS app cannot assume it can remain active indefinitely in the background as a local server.
- Importing a pack into Neverland's sandbox does not automatically install or activate it in Minecraft.
- Applying packs must use a supported Minecraft import/share workflow or a verified integration path.
- A network proxy must be tested against current Bedrock protocol behavior and iOS lifecycle restrictions before it is treated as viable.

## Initial implementation boundary

The first milestone is a buildable Swift core with unit tests. It does not yet connect to Minecraft, proxy Bedrock traffic, extract archives, or activate packs in-game. Those capabilities require separate implementation and device testing.
