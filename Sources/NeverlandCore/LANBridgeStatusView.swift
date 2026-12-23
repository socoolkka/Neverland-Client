import SwiftUI

public struct LANBridgeStatusView: View {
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

                    Text("Connect your Nintendo Switch and iPhone to the same Wi-Fi. Neverland is being built to appear in Minecraft's LAN games list, like Flarial.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.58))

                    statusCard(
                        title: "LAN discovery",
                        value: "Not implemented",
                        detail: "The iPhone does not yet advertise a NetherNet-compatible LAN world on UDP 7551.",
                        symbol: "dot.radiowaves.left.and.right",
                        tint: .orange
                    )

                    statusCard(
                        title: "Switch join handshake",
                        value: "Not implemented",
                        detail: "The Bedrock handshake and session setup still need to be implemented and tested against the Switch version.",
                        symbol: "gamecontroller",
                        tint: .orange
                    )

                    statusCard(
                        title: "Upstream connection",
                        value: "Server check only",
                        detail: "The existing /v1/join checker reads server metadata. It does not authenticate, create a WebRTC session, or forward game traffic.",
                        symbol: "network",
                        tint: .yellow
                    )

                    statusCard(
                        title: "Mods and resource packs",
                        value: "Not connected",
                        detail: "Imported files are stored in Neverland only. They are not yet applied to a live Minecraft session.",
                        symbol: "square.3.layers.3d",
                        tint: .orange
                    )

                    NavigationLink {
                        BedrockServerProbeView()
                    } label: {
                        HStack {
                            Image(systemName: "server.rack")
                            Text("Check NetherNet Server")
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

                    VStack(alignment: .leading, spacing: 7) {
                        Text("TEST SETUP")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.4))
                        Text("Switch + iPhone on the same Wi-Fi. Keep Neverland open while testing. The LAN host is not ready yet, so it will not appear in Minecraft's LAN list at this stage.")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .padding(15)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                }
                .padding(22)
            }
        }
        .navigationTitle("LAN Bridge")
        .preferredColorScheme(.dark)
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
