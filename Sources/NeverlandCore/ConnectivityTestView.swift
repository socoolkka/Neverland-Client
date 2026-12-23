import SwiftUI

public struct ConnectivityTestView: View {
    @State private var stunHost = "stun.l.google.com"
    @State private var stunPort = "19302"
    @State private var iceHost = ""
    @State private var icePort = "5000"
    @State private var iceUsername = ""
    @State private var icePassword = ""
    @State private var icePriority = "1845501695"
    @State private var result = "Not tested"
    @State private var isTesting = false

    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("CONNECTIVITY DIAGNOSTICS")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.45))
                    Text("Network Test")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Run a real UDP STUN request or an authenticated ICE connectivity check. ICE testing requires credentials and a candidate supplied by a compatible peer.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.58))

                    group(title: "STUN SERVER") {
                        field("Host", text: $stunHost)
                        field("Port", text: $stunPort)
                        actionButton("Test STUN Binding") {
                            guard let port = UInt16(stunPort), port > 0 else {
                                result = "Invalid STUN port."
                                return
                            }
                            isTesting = true
                            result = "Sending STUN Binding Request..."
                            Task {
                                do {
                                    let response = try await STUNBindingClient.query(host: stunHost, port: port)
                                    let mapped = response.xorMappedIPv4
                                    result = "STUN success\nMapped address: \(mapped?.address ?? "unknown"):\(mapped?.port ?? 0)"
                                } catch {
                                    result = "STUN failed: \(error.localizedDescription)"
                                }
                                isTesting = false
                            }
                        }
                    }

                    group(title: "ICE PEER CHECK") {
                        field("Remote candidate IP / host", text: $iceHost)
                        field("Remote candidate port", text: $icePort)
                        field("ICE username (remote:local)", text: $iceUsername)
                        field("Remote ICE password", text: $icePassword, secure: true)
                        field("Local candidate priority", text: $icePriority)
                        actionButton("Send ICE Connectivity Check") {
                            guard let port = UInt16(icePort), port > 0,
                                  let priority = UInt32(icePriority), priority > 0,
                                  !iceHost.isEmpty, !iceUsername.isEmpty, !icePassword.isEmpty else {
                                result = "Enter a valid remote candidate, port, username, password, and priority."
                                return
                            }
                            isTesting = true
                            result = "Sending authenticated ICE Binding Request..."
                            Task {
                                do {
                                    try await ICEConnectivityCheckClient.check(
                                        remoteHost: iceHost,
                                        remotePort: port,
                                        username: iceUsername,
                                        password: icePassword,
                                        localPriority: priority,
                                        role: .controlling,
                                        tieBreaker: UInt64.random(in: 1...UInt64.max)
                                    )
                                    result = "ICE check succeeded. The peer accepted the authenticated Binding Request."
                                } catch {
                                    result = "ICE check failed: \(error.localizedDescription)"
                                }
                                isTesting = false
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("RESULT")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.45))
                        Text(result)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Color.white.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        if isTesting {
                            ProgressView().tint(.white)
                        }
                    }
                }
                .padding(22)
            }
        }
        .navigationTitle("Network Test")
        .preferredColorScheme(.dark)
    }

    private func group<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(.white.opacity(0.48))
            content()
        }
        .padding(15)
        .background(Color.white.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private func field(_ title: String, text: Binding<String>, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Group {
                if secure {
                    SecureField(title, text: text)
                } else {
                    TextField(title, text: text)
                }
            }
            .autocorrectionDisabled()
            .padding(11)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .foregroundStyle(.white)
        }
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(13)
                .background(Color.white.opacity(0.13))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .disabled(isTesting)
    }
}
