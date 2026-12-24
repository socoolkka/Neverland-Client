import SwiftUI

public struct ClientHomeView: View {
    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.055, green: 0.063, blue: 0.078)
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NEVERLAND")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .tracking(4)
                            .foregroundStyle(.white.opacity(0.55))
                        Text("Client")
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Minecraft Bedrock · Switch + iPhone")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .padding(.top, 24)

                    NavigationLink {
                        ResourcePackManagerView()
                    } label: {
                        homeCard(
                            title: "Resource Packs",
                            subtitle: "Import and manage your pack files",
                            symbol: "shippingbox"
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
#if canImport(NeverlandBridge)
                        NativeLANBridgeView()
#else
                        LANBridgeStatusView()
#endif
                    } label: {
                        homeCard(
                            title: "LAN Bridge",
                            subtitle: "Connect Nintendo Switch over the same Wi-Fi",
                            symbol: "point.3.connected.trianglepath.dotted"
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        ConnectivityTestView()
                    } label: {
                        homeCard(
                            title: "Network Test",
                            subtitle: "Run STUN and ICE UDP connectivity checks",
                            symbol: "network"
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        ClientSettingsView()
                    } label: {
                        homeCard(
                            title: "Settings",
                            subtitle: "Upstream server and display preferences",
                            symbol: "slider.horizontal.3"
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text("EARLY DEVELOPMENT BUILD")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.3))
                        .frame(maxWidth: .infinity)
                }
                .padding(22)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func homeCard(title: String, subtitle: String, symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(Color.white.opacity(0.09))
                .clipShape(RoundedRectangle(cornerRadius: 13))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.48))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.35))
        }
        .padding(15)
        .background(Color.white.opacity(0.065))
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay {
            RoundedRectangle(cornerRadius: 17)
                .stroke(Color.white.opacity(0.055), lineWidth: 1)
        }
    }
}
