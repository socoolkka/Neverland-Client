import SwiftUI

public struct LANBridgeStatusView: View {
    @StateObject private var discovery = NetherNetLANDiscoveryService()
    @State private var serverURL = "https://"
    @State private var isStarting = false
    @State private var errorMessage: String?

    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("SWITCH · LOCAL NETWORK")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.45))

                    Text("LAN Bridge")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Keep the iPhone and Nintendo Switch on the same Wi-Fi. Start an advertisement for a compatible NetherNet server.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.58))

                    VStack(alignment: .leading, spacing: 9) {
                        Text("NETHERNET SERVER URL")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.45))

                        TextField("https://server.example:19132", text: $serverURL)
                            .autocorrectionDisabled()
#if os(iOS)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
#endif
                            .padding(13)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                            .foregroundStyle(.white)

                        Button(action: toggleAdvertisement) {
                            HStack {
                                if isStarting {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: discovery.state == .advertising ? "stop.fill" : "dot.radiowaves.left.and.right")
                                }
                                Text(isStarting ? "Preparing..." : (discovery.state == .advertising ? "Stop LAN Advertisement" : "Advertise on LAN"))
                                    .fontWeight(.semibold)
                                Spacer()
                            }
                            .foregroundStyle(.white)
                            .padding(14)
                            .background(discovery.state == .advertising ? Color.red.opacity(0.2) : Color.white.opacity(0.13))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .disabled(isStarting)
                    }
                    .padding(15)
                    .background(Color.white.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 15))

                    statusCard(
                        title: "LAN discovery · UDP 7551",
                        value: discoveryStateLabel,
                        detail: "Neverland responds to encrypted NetherNet LAN discovery requests. Requests answered: \(discovery.requestsAnswered).",
                        symbol: "dot.radiowaves.left.and.right",
                        tint: discovery.state == .advertising ? .green : .orange
                    )

                    statusCard(
                        title: "Switch join handshake",
                        value: "Not implemented",
                        detail: "The local Bedrock session handshake and Transfer flow are not implemented. The Switch may see an advertised world, but joining it is not ready.",
                        symbol: "gamecontroller",
                        tint: .orange
                    )

                    statusCard(
                        title: "Upstream connection",
                        value: "Server metadata only",
                        detail: "The /v1/join endpoint is checked to build the LAN world card. Authentication, WebRTC signaling, DTLS/SCTP, and game traffic forwarding are not implemented.",
                        symbol: "network",
                        tint: .yellow
                    )

                    statusCard(
                        title: "Mods and resource packs",
                        value: "Not applied to Switch",
                        detail: "Pack files can be imported and their manifests inspected. A LAN advertisement cannot inject Switch-side HUDs or client mods.",
                        symbol: "square.3.layers.3d",
                        tint: .orange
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

                    NavigationLink {
                        BedrockServerProbeView()
                    } label: {
                        HStack {
                            Image(systemName: "server.rack")
                            Text("Open Server Check")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(15)
                        .background(Color.white.opacity(0.09))
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                }
                .padding(22)
            }
        }
        .navigationTitle("LAN Bridge")
        .preferredColorScheme(.dark)
        .onDisappear {
            discovery.stop()
        }
    }

    private var discoveryStateLabel: String {
        switch discovery.state {
        case .stopped: return "Stopped"
        case .starting: return "Starting"
        case .advertising: return "Advertising"
        case .failed(let message): return "Failed: \(message)"
        }
    }

    private func toggleAdvertisement() {
        if discovery.state == .advertising {
            discovery.stop()
            return
        }

        guard let url = URL(string: serverURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            errorMessage = "Enter a valid HTTP or HTTPS server URL."
            return
        }

        isStarting = true
        errorMessage = nil

        Task {
            do {
                let info = try await BedrockServerProbe().inspect(signalingServerURL: url)
                let card = NetherNetServerCard(
                    name: info.name,
                    protocolVersion: Int32(clamping: info.protocolVersion),
                    version: info.version,
                    levelName: info.level,
                    players: Int32(clamping: info.players),
                    maxPlayers: Int32(clamping: info.maxPlayers),
                    gameType: Int32(clamping: info.gameType)
                )
                try discovery.start(advertising: card)
            } catch {
                errorMessage = error.localizedDescription
            }
            isStarting = false
        }
    }

    private func statusCard(
        title: String,
        value: String,
        detail: String,
        symbol: String,
        tint: Color
    ) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 5) {
                Text(title.uppercased())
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
