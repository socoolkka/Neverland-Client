import Foundation
import Network

public enum ICEConnectivityCheckError: Error, Equatable {
    case timedOut
    case network(String)
    case emptyResponse
}

/// Sends an authenticated ICE STUN connectivity check over UDP and validates
/// the matching Binding Success Response. This is one ICE check transaction,
/// not a complete ICE agent (no nomination scheduling, consent freshness, or TURN).
public enum ICEConnectivityCheckClient {
    public static func check(
        remoteHost: String,
        remotePort: UInt16,
        username: String,
        password: String,
        localPriority: UInt32,
        role: ICEControllingRole,
        tieBreaker: UInt64,
        useCandidate: Bool = false,
        timeout: TimeInterval = 5
    ) async throws {
        guard !remoteHost.isEmpty, remotePort > 0, timeout > 0 else {
            throw ICESTUNError.invalidInput
        }
        let request = try ICESTUNCodec.makeBindingRequest(
            username: username,
            password: password,
            priority: localPriority,
            role: role,
            tieBreaker: tieBreaker,
            useCandidate: useCandidate
        )
        let connection = NWConnection(
            host: NWEndpoint.Host(remoteHost),
            port: NWEndpoint.Port(rawValue: remotePort)!,
            using: .udp
        )
        let queue = DispatchQueue(label: "Neverland.ICEConnectivityCheck")
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let lock = NSLock()
            var finished = false
            func finish(_ result: Result<Void, Error>) {
                lock.lock()
                guard !finished else { lock.unlock(); return }
                finished = true
                lock.unlock()
                connection.stateUpdateHandler = nil
                connection.cancel()
                continuation.resume(with: result)
            }
            let timeoutTask = DispatchWorkItem { finish(.failure(ICEConnectivityCheckError.timedOut)) }
            queue.asyncAfter(deadline: .now() + timeout, execute: timeoutTask)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: request.bytes, completion: .contentProcessed { error in
                        if let error {
                            timeoutTask.cancel()
                            finish(.failure(ICEConnectivityCheckError.network(error.localizedDescription)))
                            return
                        }
                        connection.receiveMessage { data, _, _, error in
                            timeoutTask.cancel()
                            if let error {
                                finish(.failure(ICEConnectivityCheckError.network(error.localizedDescription)))
                                return
                            }
                            guard let data, !data.isEmpty else {
                                finish(.failure(ICEConnectivityCheckError.emptyResponse))
                                return
                            }
                            do {
                                try ICESTUNCodec.validateBindingSuccess(
                                    data,
                                    transactionID: request.transactionID,
                                    password: password
                                )
                                finish(.success(()))
                            } catch {
                                finish(.failure(error))
                            }
                        }
                    })
                case .failed(let error):
                    timeoutTask.cancel()
                    finish(.failure(ICEConnectivityCheckError.network(error.localizedDescription)))
                default: break
                }
            }
            connection.start(queue: queue)
        }
    }
}
