import SwiftUI

public struct ClientSettingsView: View {
    @AppStorage("upstreamURL") private var upstreamURL = "https://"
    @AppStorage("keepScreenAwake") private var keepScreenAwake = true

    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("SETTINGS")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.45))

                    VStack(alignment: .leading, spacing: 9) {
                        Text("UPSTREAM NETHERNET SERVER URL")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.45))

                        TextField("https://server.example:19132", text: $upstreamURL)
                            .autocorrectionDisabled()
#if os(iOS)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
#endif
                            .padding(13)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                            .foregroundStyle(.white)

                        Text("The upstream must support NetherNet HTTP signaling and allow offline Bedrock login. RakNet-only and online-auth-only servers cannot be used.")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .padding(15)
                    .background(Color.white.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 15))

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Keep screen awake")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("While the Switch bridge is advertising. Keep Neverland in the foreground while playing.")
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        Spacer()
                        Toggle("Keep screen awake", isOn: $keepScreenAwake)
                            .labelsHidden()
                            .tint(.green)
                    }
                    .padding(15)
                    .background(Color.white.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 15))

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Minecraft Bedrock 1.26.71 · protocol 2259")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Text("Neverland Client 0.1.0")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
                .padding(22)
            }
        }
        .navigationTitle("Settings")
        .preferredColorScheme(.dark)
    }
}
