# KSign installation build

This repository produces an **unsigned, device-architecture iOS IPA**. It is intended to be imported into KSign and signed there. GitHub Actions does not need an Apple certificate, provisioning profile, or signing secrets for this workflow.

## Build

1. Open the repository's **Actions** tab.
2. Select **Build unsigned IPA for KSign**.
3. Run the workflow manually, or use the artifact from a successful push to `main`.
4. Download the artifact named `NeverlandClient-KSign-Unsigned-IPA`.
5. Extract the artifact ZIP. The file inside is `NeverlandClient-KSign-Unsigned.ipa`.
6. Import that IPA into KSign, select a certificate/profile that supports the device and app identifier, then sign and install it.

The workflow builds for the physical iOS device SDK (`iphoneos`) with code signing disabled, then packages the app in the standard `Payload/NeverlandClient.app` IPA layout.

## Important

- This is **not** an already signed IPA. KSign performs signing.
- KSign's certificate and provisioning profile must be valid for the device and the app's bundle identifier, `com.neverland.client`.
- A revoked certificate, incompatible profile, or missing device authorization can prevent installation.
- GitHub Actions artifacts expire after 3 days.
- If GitHub reports that artifact storage quota is full, delete old Actions artifacts in the repository's Actions → Artifacts area and rerun the workflow.

## Current feature status

This workflow only creates an unsigned package for KSign. The repository now contains source implementations for Switch-side NetherNet hosting, the upstream Bedrock packet bridge, and local resource-pack delivery. These changes have not yet been compiled into a verified IPA because the latest GitHub Actions jobs failed before a runner was allocated. No IPA artifact is currently available.

The upstream dialer does not perform a separate Microsoft/Xbox login; the upstream server must allow offline/unauthenticated Bedrock login. The final Switch join, resource-pack acceptance, and gameplay path still require a successful iOS build and physical Switch testing. Switch-side code mods and HUD injection are not implemented.


Current build target: iOS 16 or later. The IPA is unsigned; import it into KSign and sign it with a certificate and provisioning profile that include the device.
