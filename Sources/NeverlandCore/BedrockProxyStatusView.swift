import SwiftUI

public struct BedrockProxyStatusView: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 18) {
                Text("BEDROCK INTEGRATION")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.45))

                Text("Proxy Runtime")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                statusCard(
                    title: "Runtime",
                    value: "Not connected",
                    detail: "The networking engine is not implemented yet.",
                    symbol: "pause.circle"
                )

                statusCard(
                    title: "Target transport",
                    value: "NetherNet",
                    detail: "The current Bedrock transport target. Legacy RakNet is not the forward-compatible path.",
                    symbol: "network"
                )

                statusCard(
                    title: "iOS integration",
                    value: "Under investigation",
                    detail: "A normal iOS app cannot transparently take over Minecraft's traffic. Network Extension requires the appropriate entitlement and has specific limits.",
                    symbol: "iphone"
                )

                Spacer()
            }
            .padding(22)
        }
        .navigationTitle("Bedrock Proxy")
        .preferredColorScheme(.dark)
    }

    private func statusCard(
        title: String,
        value: String,
        detail: String,
        symbol: String
    ) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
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
