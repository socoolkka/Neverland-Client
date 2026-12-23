import Foundation

public enum NetherNetProtocol {
    public static let gameVersion = "1.26.71"
    public static let protocolVersion: Int32 = 2259
}

public enum NetherNetDataChannel: Sendable {
    case reliable
    case unreliable
}

public enum NetherNetFramingError: Error, Equatable {
    case emptyFrame
    case invalidFragmentSequence(expected: UInt8, received: UInt8)
    case fragmentWithoutStart
    case unreliableFragment
    case messageTooLarge(limit: Int)
}

/// Implements the one-byte NetherNet data-channel framing used by both
/// ReliableDataChannel and UnreliableDataChannel.
public struct NetherNetDataFramer: Sendable {
    public let channel: NetherNetDataChannel
    public let maximumMessageSize: Int
    private var fragments = Data()
    private var expectedRemainingFragments: UInt8?

    public init(channel: NetherNetDataChannel, maximumMessageSize: Int = 16 * 1024 * 1024) {
        self.channel = channel
        self.maximumMessageSize = max(1, maximumMessageSize)
    }

    /// Removes the NetherNet frame header and returns a complete application
    /// message. Reliable fragmented messages return nil until the final frame.
    public mutating func receive(_ frame: Data) throws -> Data? {
        guard let header = frame.first else {
            throw NetherNetFramingError.emptyFrame
        }
        let payload = Data(frame.dropFirst())

        switch channel {
        case .unreliable:
            guard header == 0 else {
                throw NetherNetFramingError.unreliableFragment
            }
            guard payload.count <= maximumMessageSize else {
                throw NetherNetFramingError.messageTooLarge(limit: maximumMessageSize)
            }
            return payload

        case .reliable:
            if let expected = expectedRemainingFragments {
                guard header == expected else {
                    reset()
                    throw NetherNetFramingError.invalidFragmentSequence(
                        expected: expected,
                        received: header
                    )
                }
                try append(payload)
                if header == 0 {
                    let complete = fragments
                    reset()
                    return complete
                }
                expectedRemainingFragments = header - 1
                return nil
            }

            if header == 0 {
                guard payload.count <= maximumMessageSize else {
                    throw NetherNetFramingError.messageTooLarge(limit: maximumMessageSize)
                }
                return payload
            }

            fragments = Data()
            try append(payload)
            expectedRemainingFragments = header - 1
            return nil
        }
    }

    public mutating func reset() {
        fragments.removeAll(keepingCapacity: true)
        expectedRemainingFragments = nil
    }

    private mutating func append(_ payload: Data) throws {
        guard fragments.count + payload.count <= maximumMessageSize else {
            reset()
            throw NetherNetFramingError.messageTooLarge(limit: maximumMessageSize)
        }
        fragments.append(payload)
    }

    /// Wraps a single complete application message. Fragmentation is handled
    /// separately by the sender when the negotiated SCTP limit is exceeded.
    public static func frame(_ message: Data) -> Data {
        var result = Data([0])
        result.append(message)
        return result
    }
}
