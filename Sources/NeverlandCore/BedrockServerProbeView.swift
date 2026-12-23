import SwiftUI

public struct BedrockServerProbeView: View {
    @State private var serverURL = "https://"
    @State private var serverInfo: BedrockServerInfo?
    @State private var errorMessage: String?
    @State private var isChecking = false

    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("SERVER COMPATIBILITY")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.45))

                    Text("NetherNet Check")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Enter the server's HTTP(S) signaling base URL. This checks the documented /v1/join endpoint; it does not connect to a Minecraft world.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.55))

                    TextField("https://server.example", text: $serverURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.white)

                    Button(action: inspectServer) {
                        HStack {
                            if isChecking {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "antenna.radiowaves.left.and.right")
                            }
                            Text(isChecking ? "Checking..." : "Check Server")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(Color.white.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.white)
                    }
                    .disabled(isChecking || serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if let info = serverInfo {
                        infoCard(info)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 13))
                            .foregroundStyle(.orange)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(22)
            }
        }
        .navigationTitle("Server Check")
        .preferredColorScheme(.dark)
    }

    private func infoCard(_ info: BedrockServerInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(info.name)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            detailRow("Game version", info.version)
            detailRow("Protocol", String(info.protocolVersion))
            detailRow("World", info.level)
            detailRow("Players", "\(info.players) / \(info.maxPlayers)")
            detailRow("Game mode", gameModeName(info.gameType))
            Text("NetherNet signaling endpoint responded successfully.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.green)
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.white.opacity(0.5))
            Spacer()
            Text(value).foregroundStyle(.white)
                .multilineTextAlignment(.trailing)
        }
        .font(.system(size: 13))
    }

    private func gameModeName(_ value: Int) -> String {
        switch value {
        case 0: return "Survival"
        case 1: return "Creative"
        case 2: return "Adventure"
        default: return "Unknown (\(value))"
        }
    }

    private func inspectServer() {
        guard let url = URL(string: serverURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            errorMessage = "Enter a valid HTTP or HTTPS URL."
            serverInfo = nil
            return
        }

        isChecking = true
        errorMessage = nil
        serverInfo = nil

        Task {
            do {
                let result = try await BedrockServerProbe().inspect(signalingServerURL: url)
                serverInfo = result
            } catch let error as BedrockServerProbeError {
                switch error {
                case .invalidURL:
                    errorMessage = "The URL must start with http:// or https:// and include a host."
                case .unsupportedServer:
                    errorMessage = "This server does not expose the NetherNet /v1/join endpoint."
                case .invalidResponse, .invalidServerInfo:
                    errorMessage = "The server returned an invalid response."
                case .httpStatus(let code):
                    errorMessage = "The server returned HTTP \(code)."
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isChecking = false
        }
    }
}
