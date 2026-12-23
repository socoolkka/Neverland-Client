import Foundation

public enum ICECandidateType: String, Equatable, Sendable {
    case host
    case serverReflexive = "srflx"
    case peerReflexive = "prflx"
    case relay
}

public enum ICECandidateError: Error, Equatable {
    case malformed
    case unsupportedTransport
    case invalidPort
    case invalidPriority
    case invalidComponent
}

public struct ICECandidate: Equatable, Sendable {
    public let foundation: String
    public let component: UInt16
    public let transport: String
    public let priority: UInt32
    public let address: String
    public let port: UInt16
    public let type: ICECandidateType

    public static func parse(_ value: String) throws -> ICECandidate {
        let parts = value.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard parts.count >= 8,
              parts[0].hasPrefix("candidate:"),
              !parts[0].dropFirst("candidate:".count).isEmpty,
              parts[6].lowercased() == "typ",
              let component = UInt16(parts[1]),
              let priority = UInt32(parts[3]),
              let port = UInt16(parts[5]),
              port > 0,
              let type = ICECandidateType(rawValue: parts[7].lowercased()) else {
            throw ICECandidateError.malformed
        }
        guard component == 1 || component == 2 else {
            throw ICECandidateError.invalidComponent
        }
        guard parts[2].lowercased() == "udp" || parts[2].lowercased() == "tcp" else {
            throw ICECandidateError.unsupportedTransport
        }
        guard priority > 0 else { throw ICECandidateError.invalidPriority }
        return ICECandidate(
            foundation: String(parts[0].dropFirst("candidate:".count)),
            component: component,
            transport: parts[2].lowercased(),
            priority: priority,
            address: parts[4],
            port: port,
            type: type
        )
    }
}

public enum ICECandidatePairState: Equatable, Sendable {
    case frozen
    case waiting
    case inProgress
    case succeeded
    case failed
}

public struct ICECandidatePair: Equatable, Sendable {
    public let local: ICECandidate
    public let remote: ICECandidate
    public let priority: UInt64
    public private(set) var state: ICECandidatePairState

    public init(local: ICECandidate, remote: ICECandidate) throws {
        guard local.component == remote.component,
              local.transport == remote.transport else {
            throw ICECandidateError.malformed
        }
        let controlling = UInt64(max(local.priority, remote.priority))
        let controlled = UInt64(min(local.priority, remote.priority))
        self.local = local
        self.remote = remote
        self.priority = (UInt64(1) << 32) * controlled +
            2 * controlling + (local.priority > remote.priority ? 1 : 0)
        self.state = .frozen
    }

    public mutating func markWaiting() {
        guard state == .frozen else { return }
        state = .waiting
    }

    public mutating func beginCheck() {
        guard state == .waiting else { return }
        state = .inProgress
    }

    public mutating func completeCheck(succeeded: Bool) {
        guard state == .inProgress else { return }
        state = succeeded ? .succeeded : .failed
    }
}

/// Builds and orders compatible ICE candidate pairs. Connectivity checks are
/// deliberately driven by the caller; this type does not claim a pair works.
public struct ICEChecklist: Equatable, Sendable {
    public private(set) var pairs: [ICECandidatePair] = []

    public init(local: [ICECandidate], remote: [ICECandidate]) throws {
        var built: [ICECandidatePair] = []
        for localCandidate in local {
            for remoteCandidate in remote where
                localCandidate.component == remoteCandidate.component &&
                localCandidate.transport == remoteCandidate.transport {
                built.append(try ICECandidatePair(local: localCandidate, remote: remoteCandidate))
            }
        }
        self.pairs = built.sorted { $0.priority > $1.priority }
    }

    public mutating func markNextPairWaiting() {
        guard let index = pairs.firstIndex(where: { $0.state == .frozen }) else { return }
        pairs[index].markWaiting()
    }

    public mutating func beginNextCheck() {
        guard let index = pairs.firstIndex(where: { $0.state == .waiting }) else { return }
        pairs[index].beginCheck()
    }

    public mutating func completeNextCheck(succeeded: Bool) {
        guard let index = pairs.firstIndex(where: { $0.state == .inProgress }) else { return }
        pairs[index].completeCheck(succeeded: succeeded)
    }
}
