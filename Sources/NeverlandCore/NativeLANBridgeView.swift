#if canImport(NeverlandBridge)
import SwiftUI
import NeverlandBridge
#if canImport(UIKit)
import UIKit
#endif

public struct NativeLANBridgeView: View {
    @StateObject private var packStore = ResourcePackStore()
    @StateObject private var signIn = MicrosoftSignInModel()
    @AppStorage("upstreamURL") private var serverURL = "https://"
    @State private var status = "stopped"
    @State private var playerCount: Int32 = 0
    @State private var isStarting = false
    @State private var errorMessage: String?

    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("SWITCH · LOCAL NETWORK")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.45))

                    Text("LAN Bridge")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("The iPhone advertises a NetherNet world on UDP 7551 and forwards Switch sessions to the upstream Bedrock server. Keep this app open and both devices on the same Wi-Fi.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.58))

                    MicrosoftSignInCard(model: signIn)

                    VStack(alignment: .leading, spacing: 9) {
                        Text("UPSTREAM NETHERNET SERVER URL")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.45))

                        TextField("https://server.example:19132", text: $serverURL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .padding(13)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                            .foregroundStyle(.white)

                        Button(action: toggleBridge) {
                            HStack {
                                if isStarting {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: status == "advertising" ? "stop.fill" : "dot.radiowaves.left.and.right")
                                }
                                Text(isStarting ? "Preparing..." : (status == "advertising" ? "Stop Switch Bridge" : "Start Switch Bridge"))
                                    .fontWeight(.semibold)
                                Spacer()
                            }
                            .foregroundStyle(.white)
                            .padding(14)
                            .background(status == "advertising" ? Color.red.opacity(0.2) : Color.white.opacity(0.13))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .disabled(isStarting || (signIn.state != .signedIn && status != "advertising"))

                        Button {
                            refreshStatus()
                        } label: {
                            HStack {
                                Image(systemName: "arrow.clockwise")
                                Text("Refresh status")
                                Spacer()
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(15)
                    .background(Color.white.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 15))

                    statusCard(
                        title: "NETHERNET LAN DISCOVERY",
                        value: status == "advertising" ? "Advertising" : status,
                        detail: "The native bridge uses the NetherNet discovery and signaling implementation. Switch sessions are accepted over WebRTC data channels.",
                        symbol: "dot.radiowaves.left.and.right",
                        tint: status == "advertising" ? .green : .orange
                    )

                    statusCard(
                        title: "ACTIVE SWITCH SESSIONS",
                        value: "\(playerCount)",
                        detail: "Connected clients currently being forwarded to the upstream server.",
                        symbol: "gamecontroller",
                        tint: .green
                    )

                    statusCard(
                        title: "GAME PACKET BRIDGE",
                        value: "Gophertunnel",
                        detail: "Bedrock login, encryption, spawning and packet forwarding are handled by the Bedrock protocol library. The upstream server must support NetherNet HTTP signaling.",
                        symbol: "arrow.left.arrow.right",
                        tint: .green
                    )

                    statusCard(
                        title: "SELECTED RESOURCE PACKS",
                        value: "\(packStore.packs.filter(\.isEnabled).count)",
                        detail: "Enabled packs are sent to new Switch sessions through the Bedrock resource-pack handshake.",
                        symbol: "shippingbox",
                        tint: .green
                    )

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 12))
                            .foregroundStyle(.orange)
                            .padding(13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                    }

                    Text("The Switch and iPhone must be on the same Wi-Fi. iOS may suspend network hosting when the app is sent to the background.")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.42))
                }
                .padding(22)
            }
        }
        .navigationTitle("LAN Bridge")
        .preferredColorScheme(.dark)
        .onAppear(perform: refreshStatus)
    }

    private func toggleBridge() {
        if status == "advertising" {
            BridgeStop()
            setKeepAwake(false)
            refreshStatus()
            return
        }

        guard let url = URL(string: serverURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil else {
            errorMessage = "Enter an HTTPS NetherNet server URL, or an HTTP URL on your local network."
            return
        }

        isStarting = true
        errorMessage = nil

        Task {
            do {
                let info = try await BedrockServerProbe().inspect(signalingServerURL: url)
                let result = BridgeStart(
                    url.absoluteString,
                    info.name,
                    info.level,
                    info.version,
                    Int32(clamping: info.protocolVersion),
                    Int32(clamping: info.players),
                    Int32(clamping: info.maxPlayers),
                    Int32(clamping: info.gameType)
                )
                refreshStatus()
                setKeepAwake(status == "advertising")
                if result.hasPrefix("error:") {
                    errorMessage = String(result.dropFirst(7))
                } else {
                    for pack in packStore.packs where pack.isEnabled {
                        let packResult = BridgeAddResourcePack(packStore.fileURL(for: pack).path)
                        if packResult.hasPrefix("error:") {
                            errorMessage = String(packResult.dropFirst(7))
                            break
                        }
                    }
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isStarting = false
        }
    }

    private func setKeepAwake(_ enabled: Bool) {
#if canImport(UIKit)
        let preference = UserDefaults.standard.object(forKey: "keepScreenAwake") as? Bool ?? true
        UIApplication.shared.isIdleTimerDisabled = enabled && preference
#endif
    }

    private func refreshStatus() {
        status = BridgeStatus()
        playerCount = BridgePlayerCount()
        let bridgeError = BridgeLastError()
        if !bridgeError.isEmpty {
            errorMessage = bridgeError
        }
    }

    private func statusCard(title: String, value: String, detail: String, symbol: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.45))
                Text(value)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.52))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .background(Color.white.opacity(0.065))
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }
}
#endif
