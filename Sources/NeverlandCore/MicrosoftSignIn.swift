#if canImport(NeverlandBridge)
import SwiftUI
import NeverlandBridge
import Security

/// Stores the signed-in player's Microsoft/Xbox token in the Keychain so the
/// app can reconnect to the upstream server without asking to sign in again.
enum MicrosoftTokenStore {
    private static let service = "com.neverland.client.msaltoken"
    private static let account = "default"

    static func save(_ tokenJSON: String) {
        let data = Data(tokenJSON.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    static func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// Drives the Go bridge's Microsoft device-auth login and shows the
/// verification code until sign-in completes.
@MainActor
public final class MicrosoftSignInModel: ObservableObject {
    public enum State: Equatable {
        case signedOut
        case waitingForCode
        case waitingForUser(verificationURI: String, userCode: String)
        case signedIn
        case failed(String)
    }

    @Published public private(set) var state: State = .signedOut
    private var pollTask: Task<Void, Never>?

    public init() {
        if let saved = MicrosoftTokenStore.load(), BridgeImportToken(saved) == "ok" {
            state = .signedIn
        }
    }

    public func signIn() {
        pollTask?.cancel()
        state = .waitingForCode
        let result = BridgeBeginLogin()
        if result.hasPrefix("error:") {
            state = .failed(String(result.dropFirst(7)))
            return
        }
        pollTask = Task { await poll() }
    }

    public func signOut() {
        pollTask?.cancel()
        BridgeSignOut()
        MicrosoftTokenStore.clear()
        state = .signedOut
    }

    private func poll() async {
        while !Task.isCancelled {
            let status = BridgeLoginStatus()
            switch status {
            case "waiting":
                let uri = BridgeLoginVerificationURI()
                let code = BridgeLoginUserCode()
                if !uri.isEmpty, !code.isEmpty {
                    state = .waitingForUser(verificationURI: uri, userCode: code)
                }
            case "success":
                let token = BridgeExportToken()
                if !token.isEmpty {
                    MicrosoftTokenStore.save(token)
                }
                state = .signedIn
                return
            case "error":
                state = .failed(BridgeLoginError())
                return
            default:
                break
            }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }
    }
}

public struct MicrosoftSignInCard: View {
    @ObservedObject var model: MicrosoftSignInModel

    public init(model: MicrosoftSignInModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("MICROSOFT ACCOUNT")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(.white.opacity(0.45))

            switch model.state {
            case .signedOut:
                Text("Sign in with the Microsoft account you play Minecraft with. This is required so the upstream server sees your real, authenticated account.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.58))
                signInButton
            case .waitingForCode:
                HStack {
                    ProgressView().tint(.white)
                    Text("Requesting a sign-in code...")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.7))
                }
            case .waitingForUser(let uri, let code):
                Text("Go to \(uri) and enter this code:")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
                Text(code)
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.vertical, 4)
                if let url = URL(string: uri) {
                    Link("Open sign-in page", destination: url)
                        .font(.system(size: 13, weight: .semibold))
                }
            case .signedIn:
                HStack {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                    Text("Signed in")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Sign out") { model.signOut() }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
            case .failed(let message):
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
                signInButton
            }
        }
        .padding(15)
        .background(Color.white.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private var signInButton: some View {
        Button(action: model.signIn) {
            HStack {
                Image(systemName: "person.crop.circle.badge.checkmark")
                Text("Sign in with Microsoft")
                    .fontWeight(.semibold)
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(14)
            .background(Color.white.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}
#endif
