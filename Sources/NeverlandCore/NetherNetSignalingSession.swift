import Foundation

public enum NetherNetSignalingState: Equatable, Sendable {
    case idle
    case offerReceived(connectionID: UInt64)
    case answerReceived(connectionID: UInt64)
    case failed(connectionID: UInt64, code: String)
}

public enum NetherNetSignalingSessionError: Error, Equatable {
    case noActiveSession
    case connectionIDMismatch(expected: UInt64, received: UInt64)
}

/// Tracks the signaling exchange for one NetherNet peer connection.
/// This is signaling state only; it does not establish ICE, DTLS, or SCTP.
public struct NetherNetSignalingSession: Equatable, Sendable {
    public private(set) var state: NetherNetSignalingState = .idle
    public private(set) var connectionID: UInt64?
    public private(set) var remoteOffer: String?
    public private(set) var remoteAnswer: String?
    public private(set) var remoteCandidates: [String] = []

    public init() {}

    public mutating func receive(_ signal: NetherNetSignal) throws {
        switch signal.kind {
        case .connectRequest:
            connectionID = signal.connectionID
            remoteOffer = signal.payload
            remoteAnswer = nil
            remoteCandidates = []
            state = .offerReceived(connectionID: signal.connectionID)

        case .connectResponse:
            try requireActiveConnection(signal.connectionID)
            remoteAnswer = signal.payload
            state = .answerReceived(connectionID: signal.connectionID)

        case .candidateAdd:
            try requireActiveConnection(signal.connectionID)
            remoteCandidates.append(signal.payload)

        case .connectError:
            try requireActiveConnection(signal.connectionID)
            state = .failed(connectionID: signal.connectionID, code: signal.payload)
        }
    }

    public mutating func reset() {
        state = .idle
        connectionID = nil
        remoteOffer = nil
        remoteAnswer = nil
        remoteCandidates = []
    }

    private func requireActiveConnection(_ received: UInt64) throws {
        guard let expected = connectionID else {
            throw NetherNetSignalingSessionError.noActiveSession
        }
        guard expected == received else {
            throw NetherNetSignalingSessionError.connectionIDMismatch(
                expected: expected,
                received: received
            )
        }
    }
}
