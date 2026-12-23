# iOS UI Integration

The package now exposes two SwiftUI entry views:

- `ClientHomeView()` — the Neverland home screen.
- `ResourcePackManagerView()` — import and manage pack files.

Add the repository as a local Swift package dependency to an iOS app target, then use this as the app's root view:

```swift
import SwiftUI
import NeverlandCore

@main
struct NeverlandApp: App {
    var body: some Scene {
        WindowGroup {
            ClientHomeView()
        }
    }
}
```

## Resource-pack import behavior

The manager uses the iOS document picker and copies selected `.mcpack`, `.mcaddon`, and `.zip` files into the app's Documents directory. Its JSON index preserves the library between launches. Users can toggle the app's local enabled state, share an imported file, or delete it.

**Important:** the enabled toggle currently represents Neverland's local library state only. It does not activate a pack inside Minecraft. Minecraft handoff, archive inspection, manifest parsing, and pack activation remain future work and must use a supported iOS/Minecraft workflow.
