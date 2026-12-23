import Foundation

public enum NetherNetSignalKind: String, Equatable, Sendable {
    case connectRequest = "CONNECTREQUEST"
    case connectResponse = "CONNECTRESPONSE"
    case candidateAdd = "CANDIDATEADD"
    case connectError = "CONNECTERROR"
}

public enum NetherNetSignalError: Error, Equatable {
    case malformed
    case invalidConnectionID
    case unsupportedKind
    case emptyPayload
}

public struct NetherNetSignal: Equatable, Sendable {
    public let kind: NetherNetSignalKind
    public let connectionID: UInt64
    public let payload: String

    public init(kind: NetherNetSignalKind, connectionID: UInt64, payload: String) {
        self.kind = kind
        self.connectionID = connectionID
        self.payload = payload
    }

    /// Parses the NetherNet signaling envelope: TYPE connectionId payload.
    /// The payload is preserved verbatim because SDP and ICE candidates may contain spaces.
    public static func parse(_ text: String) throws -> NetherNetSignal {
        let parts = text.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, !parts[0].isEmpty, !parts[1].isEmpty else {
            throw NetherNetSignalError.malformed
        }
        guard let kind = NetherNetSignalKind(rawValue: String(parts[0])) else {
            throw NetherNetSignalError.unsupportedKind
        }
        guard let id = UInt64(parts[1]) else {
            throw NetherNetSignalError.invalidConnectionID
        }
        let payload = String(parts[2])
        guard !payload.isEmpty else {
            throw NetherNetSignalError.emptyPayload
        }
        return NetherNetSignal(kind: kind, connectionID: id, payload: payload)
    }

    public var encoded: String {
        "\(kind.rawValue) \(connectionID) \(payload)"
    }
}
