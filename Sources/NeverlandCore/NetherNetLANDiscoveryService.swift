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

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.neverland.nethernet-discovery")
    private var serverCard: NetherNetServerCard?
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
        guard
            let packet = try? NetherNetDiscoveryCodec.decode(data),
            NetherNetDiscoveryCodec.isDiscoveryRequest(packet),
            let card = serverCard,
            let response = try? NetherNetDiscoveryCodec.response(senderID: networkID, card: card)
        else {
            return
        }

        connection.send(content: response, completion: .contentProcessed { [weak self] error in
            guard error == nil else { return }
            Task { @MainActor in
                self?.requestsAnswered += 1
            }
        })
    }
}
