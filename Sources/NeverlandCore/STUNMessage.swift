import Foundation

public enum STUNMessageType: UInt16, Equatable, Sendable {
    case bindingRequest = 0x0001
    case bindingSuccessResponse = 0x0101
    case bindingErrorResponse = 0x0111
}

public enum STUNCodecError: Error, Equatable {
    case truncated
    case invalidHeader
    case invalidLength
    case unsupportedAddressFamily
    case missingMappedAddress
}

/// Minimal RFC 5389 STUN codec for ICE connectivity checks.
/// Supports Binding messages and XOR-MAPPED-ADDRESS for IPv4.
public struct STUNMessage: Equatable, Sendable {
    public static let magicCookie: UInt32 = 0x2112A442
    public let type: STUNMessageType
    public let transactionID: Data
    public let xorMappedIPv4: (address: String, port: UInt16)?

    public static func == (lhs: STUNMessage, rhs: STUNMessage) -> Bool {
        lhs.type == rhs.type &&
        lhs.transactionID == rhs.transactionID &&
        lhs.xorMappedIPv4?.address == rhs.xorMappedIPv4?.address &&
        lhs.xorMappedIPv4?.port == rhs.xorMappedIPv4?.port
    }

    public init(
        type: STUNMessageType,
        transactionID: Data,
        xorMappedIPv4: (address: String, port: UInt16)? = nil
    ) throws {
        guard transactionID.count == 12 else { throw STUNCodecError.invalidHeader }
        self.type = type
        self.transactionID = transactionID
        self.xorMappedIPv4 = xorMappedIPv4
    }

    public static func bindingRequest(transactionID: Data) throws -> Data {
        try encode(STUNMessage(type: .bindingRequest, transactionID: transactionID))
    }

    public static func bindingSuccess(
        transactionID: Data,
        mappedAddress: String,
        mappedPort: UInt16
    ) throws -> Data {
        try encode(STUNMessage(
            type: .bindingSuccessResponse,
            transactionID: transactionID,
            xorMappedIPv4: (mappedAddress, mappedPort)
        ))
    }

    public static func encode(_ message: STUNMessage) throws -> Data {
        var attributes = Data()
        if let mapped = message.xorMappedIPv4 {
            let octets = mapped.address.split(separator: ".").compactMap { UInt8($0) }
            guard octets.count == 4 else { throw STUNCodecError.unsupportedAddressFamily }
            attributes.appendUInt16(0x0020)
            attributes.appendUInt16(8)
            attributes.append(0)
            attributes.append(1)
            attributes.appendUInt16(mapped.port ^ UInt16(Self.magicCookie >> 16))
            let cookie = Self.magicCookie
            for (index, octet) in octets.enumerated() {
                let shift = UInt32(24 - index * 8)
                attributes.append(octet ^ UInt8((cookie >> shift) & 0xff))
            }
        }

        var result = Data()
        result.appendUInt16(message.type.rawValue)
        result.appendUInt16(UInt16(attributes.count))
        result.appendUInt32(Self.magicCookie)
        result.append(message.transactionID)
        result.append(attributes)
        return result
    }

    public static func decode(_ data: Data) throws -> STUNMessage {
        guard data.count >= 20 else { throw STUNCodecError.truncated }
        let typeRaw = data.readUInt16(at: 0)
        guard let type = STUNMessageType(rawValue: typeRaw),
              data.readUInt32(at: 4) == magicCookie else {
            throw STUNCodecError.invalidHeader
        }
        let length = Int(data.readUInt16(at: 2))
        guard length % 4 == 0, data.count == 20 + length else {
            throw STUNCodecError.invalidLength
        }
        let transactionID = data.subdata(in: 8..<20)
        var cursor = 20
        var mapped: (address: String, port: UInt16)?
        while cursor < data.count {
            guard cursor + 4 <= data.count else { throw STUNCodecError.truncated }
            let attributeType = data.readUInt16(at: cursor)
            let attributeLength = Int(data.readUInt16(at: cursor + 2))
            let valueStart = cursor + 4
            let valueEnd = valueStart + attributeLength
            guard valueEnd <= data.count else { throw STUNCodecError.truncated }

            if attributeType == 0x0020 {
                guard attributeLength == 8,
                      data[valueStart] == 0,
                      data[valueStart + 1] == 1 else {
                    throw STUNCodecError.unsupportedAddressFamily
                }
                let port = data.readUInt16(at: valueStart + 2) ^ UInt16(magicCookie >> 16)
                var octets: [String] = []
                for index in 0..<4 {
                    let shift = UInt32(24 - index * 8)
                    let mask = UInt8((magicCookie >> shift) & 0xff)
                    octets.append(String(data[valueStart + 4 + index] ^ mask))
                }
                mapped = (octets.joined(separator: "."), port)
            }
            cursor = valueStart + ((attributeLength + 3) & ~3)
        }
        if type == .bindingSuccessResponse && mapped == nil {
            throw STUNCodecError.missingMappedAddress
        }
        return try STUNMessage(type: type, transactionID: transactionID, xorMappedIPv4: mapped)
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        append(UInt8((value >> 8) & 0xff))
        append(UInt8(value & 0xff))
    }

    mutating func appendUInt32(_ value: UInt32) {
        append(UInt8((value >> 24) & 0xff))
        append(UInt8((value >> 16) & 0xff))
        append(UInt8((value >> 8) & 0xff))
        append(UInt8(value & 0xff))
    }

    func readUInt16(at offset: Int) -> UInt16 {
        (UInt16(self[offset]) << 8) | UInt16(self[offset + 1])
    }

    func readUInt32(at offset: Int) -> UInt32 {
        (UInt32(self[offset]) << 24) |
        (UInt32(self[offset + 1]) << 16) |
        (UInt32(self[offset + 2]) << 8) |
        UInt32(self[offset + 3])
    }
}
