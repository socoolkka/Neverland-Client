import Foundation
import Network

public enum STUNClientError: Error, Equatable {
    case timedOut
    case connectionFailed(String)
    case emptyResponse
    case transactionMismatch
    case unexpectedResponse(STUNMessageType)
}

/// Sends a real UDP STUN Binding Request and validates the matching response.
/// The caller must supply a reachable STUN server and grant local-network/network access as needed.
public enum STUNBindingClient {
    public static func query(
        host: String,
        port: UInt16 = 3478,
        timeout: TimeInterval = 5
    ) async throws -> STUNMessage {
        guard !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              port > 0, timeout > 0 else {
            throw STUNClientError.connectionFailed("Invalid STUN endpoint")
        }

        let transactionID = Data((0..<12).map { _ in UInt8.random(in: 0...255) })
        let request = try STUNMessage.bindingRequest(transactionID: transactionID)
        let connection = NWConnection(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(rawValue: port)!,
            using: .udp
        )
        let queue = DispatchQueue(label: "Neverland.STUNBindingClient")

        return try await withCheckedThrowingContinuation { continuation in
            let lock = NSLock()
            var completed = false

            func finish(_ result: Result<STUNMessage, Error>) {
                lock.lock()
                guard !completed else {
                    lock.unlock()
                    return
                }
                completed = true
                lock.unlock()
                connection.stateUpdateHandler = nil
                connection.cancel()
                continuation.resume(with: result)
            }

            let timeoutWork = DispatchWorkItem {
                finish(.failure(STUNClientError.timedOut))
            }
            queue.asyncAfter(deadline: .now() + timeout, execute: timeoutWork)

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: request, completion: .contentProcessed { error in
                        if let error {
                            timeoutWork.cancel()
                            finish(.failure(STUNClientError.connectionFailed(error.localizedDescription)))
                            return
                        }
                        connection.receiveMessage { data, _, _, error in
                            timeoutWork.cancel()
                            if let error {
                                finish(.failure(STUNClientError.connectionFailed(error.localizedDescription)))
                                return
                            }
                            guard let data, !data.isEmpty else {
                                finish(.failure(STUNClientError.emptyResponse))
                                return
                            }
                            do {
                                let response = try STUNMessage.decode(data)
                                guard response.transactionID == transactionID else {
                                    throw STUNClientError.transactionMismatch
                                }
                                guard response.type == .bindingSuccessResponse else {
                                    throw STUNClientError.unexpectedResponse(response.type)
                                }
                                finish(.success(response))
                            } catch {
                                finish(.failure(error))
                            }
                        }
                    })
                case .failed(let error):
                    timeoutWork.cancel()
                    finish(.failure(STUNClientError.connectionFailed(error.localizedDescription)))
                case .cancelled:
                    break
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }
}
