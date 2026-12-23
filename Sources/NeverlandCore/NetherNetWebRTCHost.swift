import Foundation
import CryptoKit
import Security
import WebRTC

public enum NetherNetWebRTCError: Error, LocalizedError {
    case peerConnectionUnavailable
    case missingLocalDescription
    case iceGatheringTimedOut
    case malformedFingerprint
    case identitySigningFailed
    case peerConnectionClosed
    case invalidRemoteOffer

    public var errorDescription: String? {
        switch self {
        case .peerConnectionUnavailable: return "WebRTC could not create a peer connection."
        case .missingLocalDescription: return "WebRTC did not produce a local SDP answer."
        case .iceGatheringTimedOut: return "ICE candidate gathering timed out."
        case .malformedFingerprint: return "The generated SDP did not contain a valid DTLS fingerprint."
        case .identitySigningFailed: return "The NetherNet server identity assertion could not be signed."
        case .peerConnectionClosed: return "The WebRTC peer connection is closed."
        case .invalidRemoteOffer: return "The remote SDP offer is invalid."
        }
    }
}

/// Answers a Minecraft NetherNet WebRTC offer and owns the two remote data channels.
/// The class deliberately does not pretend to implement the Bedrock login/session layer:
/// received application packets are exposed to the packet handler supplied by the app.
public final class NetherNetWebRTCHost: NSObject, RTCPeerConnectionDelegate, RTCDataChannelDelegate {
    public typealias PacketHandler = (Data, Bool) -> Void

    private static let factory: RTCPeerConnectionFactory = {
        RTCInitializeSSL()
        return RTCPeerConnectionFactory(
            encoderFactory: RTCDefaultVideoEncoderFactory(),
            decoderFactory: RTCDefaultVideoDecoderFactory()
        )
    }()

    private let packetHandler: PacketHandler
    private var peerConnection: RTCPeerConnection?
    private var reliableChannel: RTCDataChannel?
    private var unreliableChannel: RTCDataChannel?
    private var reliableReceiver = NetherNetDataFramer(channel: .reliable)
    private var unreliableReceiver = NetherNetDataFramer(channel: .unreliable)
    private var iceGatheringContinuation: CheckedContinuation<Void, Error>?
    private var iceGatheringTimeout: DispatchWorkItem?
    private let callbackQueue = DispatchQueue(label: "com.neverland.webrtc.callbacks")

    public private(set) var receivedReliableMessages = 0
    public private(set) var receivedUnreliableMessages = 0
    public private(set) var connectionStateDescription = "new"

    public init(packetHandler: @escaping PacketHandler = { _, _ in }) {
        self.packetHandler = packetHandler
        super.init()
    }

    deinit {
        iceGatheringTimeout?.cancel()
        peerConnection?.close()
    }

    public func answer(to remoteOffer: String) async throws -> String {
        guard !remoteOffer.isEmpty, remoteOffer.contains("m=application") else {
            throw NetherNetWebRTCError.invalidRemoteOffer
        }

        let configuration = RTCConfiguration()
        configuration.iceServers = []
        configuration.bundlePolicy = .maxBundle
        configuration.tcpCandidatePolicy = .disabled
        configuration.sdpSemantics = .unifiedPlan
        configuration.continualGatheringPolicy = .gatherOnce

        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        guard let peer = Self.factory.peerConnection(
            with: configuration,
            constraints: constraints,
            delegate: self
        ) else {
            throw NetherNetWebRTCError.peerConnectionUnavailable
        }
        peerConnection?.close()
        peerConnection = peer

        let cleanOffer = remoteOffer
            .components(separatedBy: .newlines)
            .filter { !$0.hasPrefix("a=identity:") }
            .joined(separator: "\r\n")
        let offer = RTCSessionDescription(type: .offer, sdp: cleanOffer)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            peer.setRemoteDescription(offer) { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        }

        let answer = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<RTCSessionDescription, Error>) in
            peer.answer(for: constraints) { sdp, error in
                if let error { continuation.resume(throwing: error); return }
                guard let sdp else {
                    continuation.resume(throwing: NetherNetWebRTCError.missingLocalDescription)
                    return
                }
                continuation.resume(returning: sdp)
            }
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            peer.setLocalDescription(answer) { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        }

        try await waitForICEGathering()
        guard let gatheredSDP = peer.localDescription?.sdp else {
            throw NetherNetWebRTCError.missingLocalDescription
        }
        return try NetherNetServerIdentity.shared.addIdentity(to: gatheredSDP)
    }

    public func close() {
        iceGatheringTimeout?.cancel()
        iceGatheringTimeout = nil
        iceGatheringContinuation?.resume(throwing: NetherNetWebRTCError.peerConnectionClosed)
        iceGatheringContinuation = nil
        reliableChannel?.close()
        unreliableChannel?.close()
        reliableChannel = nil
        unreliableChannel = nil
        peerConnection?.close()
        peerConnection = nil
        reliableReceiver.reset()
        unreliableReceiver.reset()
        connectionStateDescription = "closed"
    }

    @discardableResult
    public func send(_ payload: Data, reliably: Bool = true) -> Bool {
        let channel = reliably ? reliableChannel : unreliableChannel
        guard let channel, channel.readyState == .open else { return false }
        let framed = NetherNetDataFramer.frame(payload)
        return channel.sendData(RTCDataBuffer(data: framed, isBinary: true))
    }

    private func waitForICEGathering() async throws {
        guard let peerConnection else { throw NetherNetWebRTCError.peerConnectionClosed }
        if peerConnection.iceGatheringState == .complete { return }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            iceGatheringContinuation = continuation
            let timeout = DispatchWorkItem { [weak self] in
                guard let self, let pending = self.iceGatheringContinuation else { return }
                self.iceGatheringContinuation = nil
                pending.resume(throwing: NetherNetWebRTCError.iceGatheringTimedOut)
            }
            iceGatheringTimeout = timeout
            callbackQueue.asyncAfter(deadline: .now() + 20, execute: timeout)
        }
    }

    private func finishICEGatheringIfNeeded() {
        guard let peerConnection, peerConnection.iceGatheringState == .complete,
              let continuation = iceGatheringContinuation else { return }
        iceGatheringContinuation = nil
        iceGatheringTimeout?.cancel()
        iceGatheringTimeout = nil
        continuation.resume()
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}

    public func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        connectionStateDescription = String(describing: newState)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {
        finishICEGatheringIfNeeded()
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {
        dataChannel.delegate = self
        switch dataChannel.label {
        case "ReliableDataChannel":
            reliableChannel = dataChannel
        case "UnreliableDataChannel":
            unreliableChannel = dataChannel
        default:
            dataChannel.close()
        }
    }

    public func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {}

    public func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
        do {
            if dataChannel.label == "ReliableDataChannel" {
                guard let message = try reliableReceiver.receive(buffer.data) else { return }
                receivedReliableMessages += 1
                packetHandler(message, true)
            } else if dataChannel.label == "UnreliableDataChannel" {
                guard let message = try unreliableReceiver.receive(buffer.data) else { return }
                receivedUnreliableMessages += 1
                packetHandler(message, false)
            }
        } catch {
            if dataChannel.label == "ReliableDataChannel" { reliableReceiver.reset() }
            else { unreliableReceiver.reset() }
        }
    }
}

private final class NetherNetServerIdentity {
    static let shared = NetherNetServerIdentity()
    private let keychainService = "com.neverland.client.nethernet.identity"
    private let keychainAccount = "operator-p256-private-key"

    private lazy var privateKey: P256.Signing.PrivateKey = loadOrCreateKey()

    private init() {}

    func addIdentity(to sdp: String) throws -> String {
        let fingerprints = sdp.components(separatedBy: .newlines).compactMap { line -> (String, String)? in
            guard line.hasPrefix("a=fingerprint:") else { return nil }
            let parts = line.dropFirst("a=fingerprint:".count).split(separator: " ", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            return (String(parts[0]).lowercased(), String(parts[1]).uppercased())
        }
        guard !fingerprints.isEmpty else { throw NetherNetWebRTCError.malformedFingerprint }

        let fingerprintObjects = fingerprints.map { ["algorithm": $0.0, "digest": $0.1] }
        let fingerprintJSON = try canonicalJSON(["fingerprint": fingerprintObjects])
        let publicBytes = privateKey.publicKey.rawRepresentation
        guard publicBytes.count == 64 else { throw NetherNetWebRTCError.identitySigningFailed }

        let x = Data(publicBytes.prefix(32)).base64URL
        let y = Data(publicBytes.suffix(32)).base64URL
        let jwk: [String: Any] = ["crv": "P-256", "kty": "EC", "x": x, "y": y]

        let now = Int(Date().timeIntervalSince1970)
        let header = try canonicalJSON(["alg": "ES256", "typ": "JWT"])
        let claims = try canonicalJSON([
            "cpk": jwk,
            "iat": now,
            "exp": now + 60 * 60 * 24 * 365,
            "iss": "Neverland Client"
        ] as [String: Any])
        let signingInput = header.base64URL + "." + claims.base64URL
        let jwtSignature = try privateKey.signature(for: Data(signingInput.utf8)).rawRepresentation
        let token = signingInput + "." + jwtSignature.base64URL

        let jwsHeader = try canonicalJSON(["alg": "ES256"])
        let jwsSigningInput = jwsHeader.base64URL + "." + fingerprintJSON.base64URL
        let fingerprintSignature = try privateKey.signature(for: Data(jwsSigningInput.utf8)).rawRepresentation
        let detachedJWS = jwsHeader.base64URL + ".." + fingerprintSignature.base64URL

        let assertionData = try JSONSerialization.data(
            withJSONObject: ["token": token, "fingerprints": detachedJWS],
            options: [.sortedKeys, .withoutEscapingSlashes]
        )
        guard let assertion = String(data: assertionData, encoding: .utf8) else {
            throw NetherNetWebRTCError.identitySigningFailed
        }

        let envelopeData = try JSONSerialization.data(
            withJSONObject: [
                "idp": ["domain": "neverland.lol", "protocol": "default"],
                "assertion": assertion
            ],
            options: [.sortedKeys, .withoutEscapingSlashes]
        )
        let identityLine = "a=identity:" + envelopeData.base64URL
        var lines = sdp.components(separatedBy: .newlines)
        lines.removeAll { $0.hasPrefix("a=identity:") }
        guard let mediaIndex = lines.firstIndex(where: { $0.hasPrefix("m=") }) else {
            throw NetherNetWebRTCError.malformedFingerprint
        }
        lines.insert(identityLine, at: mediaIndex)
        return lines.joined(separator: "\r\n")
    }

    private func loadOrCreateKey() -> P256.Signing.PrivateKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let key = try? P256.Signing.PrivateKey(rawRepresentation: data) {
            return key
        }

        let key = P256.Signing.PrivateKey()
        let data = key.rawRepresentation
        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(addQuery as CFDictionary, nil)
        return key
    }

    private func canonicalJSON(_ object: Any) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: object,
            options: [.sortedKeys, .withoutEscapingSlashes]
        )
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
