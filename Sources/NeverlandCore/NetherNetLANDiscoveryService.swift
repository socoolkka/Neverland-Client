import Foundation
import Network
import Combine

@MainActor
public final class NetherNetLANDiscoveryService: ObservableObject {
    public enum State: Equatable {
        case stopped
        case starting
        case advertising
        case failed(String)
    }

    @Published public private(set) var state: State = .stopped
    @Published public private(set) var requestsAnswered = 0
    @Published public private(set) var reliableSignalsAcknowledged = 0
    @Published public private(set) var lastSignal: String?
    @Published public private(set) var lastSignalKind: NetherNetSignalKind?
    @Published public private(set) var lastConnectionID: UInt64?
    @Published public private(set) var signalingState: NetherNetSignalingState = .idle
    @Published public private(set) var remoteCandidateCount = 0

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.neverland.nethernet-discovery")
    private var serverCard: NetherNetServerCard?
    private var signalingSession = NetherNetSignalingSession()
    private var activeWebRTCHost: NetherNetWebRTCHost?
    private var networkID = UInt64.random(in: 1...UInt64.max)

    public init() {}

    public func start(advertising card: NetherNetServerCard) throws {
        stop()
        state = .starting
        serverCard = card

        do {
            let listener = try NWListener(using: .udp, on: NWEndpoint.Port(rawValue: 7551)!)
            listener.stateUpdateHandler = { [weak self] newState in
                Task { @MainActor in
                    switch newState {
                    case .ready:
                        self?.state = .advertising
                    case .failed(let error):
                        self?.state = .failed(error.localizedDescription)
                    case .cancelled:
                        self?.state = .stopped
                    default:
                        break
                    }
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.receive(on: connection)
            }
            self.listener = listener
            listener.start(queue: queue)
        } catch {
            state = .failed(error.localizedDescription)
            throw error
        }
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        serverCard = nil
        signalingSession.reset()
        activeWebRTCHost?.close()
        activeWebRTCHost = nil
        signalingState = .idle
        remoteCandidateCount = 0
        state = .stopped
    }

    private nonisolated func receive(on connection: NWConnection) {
        connection.start(queue: DispatchQueue(label: "com.neverland.nethernet-peer"))
        receiveNext(on: connection)
    }

    private nonisolated func receiveNext(on connection: NWConnection) {
        connection.receiveMessage { [weak self] data, _, _, error in
            guard let self else {
                connection.cancel()
                return
            }
            if let data, !data.isEmpty {
                Task { @MainActor in
                    self.answerIfRequest(data, on: connection)
                }
            }
            if error == nil {
                self.receiveNext(on: connection)
            } else {
                connection.cancel()
            }
        }
    }

    private func answerIfRequest(_ data: Data, on connection: NWConnection) {
        guard let packet = try? NetherNetDiscoveryCodec.decode(data) else { return }

        if NetherNetDiscoveryCodec.isDiscoveryRequest(packet) {
            guard
                let card = serverCard,
                let response = try? NetherNetDiscoveryCodec.response(senderID: networkID, card: card)
            else { return }
            send(response, on: connection) { [weak self] in
                self?.requestsAnswered += 1
            }
            return
        }

        if packet.type == 2, let text = packet.message {
            processSignal(text, senderID: packet.senderID, connection: connection)
            return
        }

        // Reliable signaling (Bedrock 26.70+) is acknowledged even if the
        // application-level envelope is malformed, preventing needless retransmits.
        guard packet.type == 3,
              packet.recipientID == networkID,
              let nonce = packet.nonce,
              let sequence = packet.sequence,
              let text = packet.message,
              let acknowledgement = try? NetherNetDiscoveryCodec.acknowledgement(
                senderID: networkID,
                recipientID: packet.senderID,
                nonce: nonce,
                sequence: sequence
              )
        else { return }

        send(acknowledgement, on: connection) { [weak self] in
            self?.reliableSignalsAcknowledged += 1
        }
        processSignal(text, senderID: packet.senderID, connection: connection)
    }

    private func processSignal(_ text: String, senderID: UInt64, connection: NWConnection) {
        lastSignal = text
        guard let signal = try? NetherNetSignal.parse(text) else {
            lastSignalKind = nil
            lastConnectionID = nil
            return
        }
        lastSignalKind = signal.kind
        lastConnectionID = signal.connectionID
        do {
            try signalingSession.receive(signal)
            signalingState = signalingSession.state
            remoteCandidateCount = signalingSession.remoteCandidates.count

            guard signal.kind == .connectRequest else { return }
            activeWebRTCHost?.close()
            let host = NetherNetWebRTCHost()
            activeWebRTCHost = host
            Task {
                do {
                    let answer = try await host.answer(to: signal.payload)
                    let responseText = NetherNetSignal(
                        kind: .connectResponse,
                        connectionID: signal.connectionID,
                        payload: answer
                    ).encoded
                    let response = try NetherNetDiscoveryCodec.message(
                        senderID: networkID,
                        recipientID: senderID,
                        text: responseText
                    )
                    send(response, on: connection) { [weak self] in
                        self?.signalingState = .answerReceived(connectionID: signal.connectionID)
                    }
                } catch {
                    let failureText = NetherNetSignal(
                        kind: .connectError,
                        connectionID: signal.connectionID,
                        payload: "WEBRTC_SETUP_FAILED"
                    ).encoded
                    if let failure = try? NetherNetDiscoveryCodec.message(
                        senderID: networkID,
                        recipientID: senderID,
                        text: failureText
                    ) {
                        send(failure, on: connection) {}
                    }
                    signalingState = .failed(connectionID: signal.connectionID, code: "WEBRTC_SETUP_FAILED")
                }
            }
        } catch {
            // Ignore out-of-session signaling rather than corrupting the active session.
        }
    }

    private func send(_ data: Data, on connection: NWConnection, completion: @escaping () -> Void) {
        connection.send(content: data, completion: .contentProcessed { error in
            guard error == nil else { return }
            Task { @MainActor in completion() }
        })
    }
}
