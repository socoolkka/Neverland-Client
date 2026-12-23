# iOS signing setup

The simulator build is not installable on a physical iPhone. An installable IPA requires Apple code signing.

## Required assets
- Apple Distribution certificate exported as a password-protected `.p12`.
- Ad Hoc provisioning profile for bundle ID `com.neverland.client`, with your iPhone UDID registered.
- Both assets must belong to the same Apple Developer team.

Add these repository secrets under Settings → Secrets and variables → Actions:
| Secret | Value |
|---|---|
| `IOS_CERTIFICATE_P12_BASE64` | Base64-encoded `.p12` |
| `IOS_CERTIFICATE_PASSWORD` | Export password for the `.p12` |
| `IOS_PROVISIONING_PROFILE_BASE64` | Base64-encoded `.mobileprovision` |
| `IOS_KEYCHAIN_PASSWORD` | Temporary random CI keychain password |

Do not commit signing assets or passwords.

## Build
Open Actions → Build installable IPA → Run workflow. Download the `NeverlandClient-IPA` artifact after a successful run. Ad Hoc builds install only on devices registered in the profile.

## Current feature status
This workflow packages the current app only. It does not complete the Switch join handshake, authenticated upstream Bedrock connection, packet bridge, or in-game mods. Those still require implementation and physical Switch testing.
