import Foundation
import CryptoKit

public enum ICEControllingRole: Equatable, Sendable {
    case controlling
    case controlled
}

public enum ICESTUNError: Error, Equatable {
    case invalidInput
    case malformedMessage
    case wrongTransaction
    case unexpectedMessageType
    case missingIntegrity
    case invalidIntegrity
    case missingFingerprint
    case invalidFingerprint
}

public struct ICESTUNRequest: Sendable {
    public let transactionID: Data
    public let bytes: Data
}

public enum ICESTUNCodec {
    private static let cookie: UInt32 = 0x2112A442
    private static let messageIntegrity: UInt16 = 0x0008
    private static let fingerprint: UInt16 = 0x8028

    public static func makeBindingRequest(
        username: String,
        password: String,
        priority: UInt32,
        role: ICEControllingRole,
        tieBreaker: UInt64,
        useCandidate: Bool = false,
        transactionID: Data = Data((0..<12).map { _ in UInt8.random(in: 0...255) })
    ) throws -> ICESTUNRequest {
        guard !username.isEmpty, !password.isEmpty, priority > 0, transactionID.count == 12 else {
            throw ICESTUNError.invalidInput
        }
        var attributes = Data()
        appendAttribute(0x0006, Data(username.utf8), to: &attributes)
        var priorityBytes = Data()
        priorityBytes.appendBE(priority)
        appendAttribute(0x0024, priorityBytes, to: &attributes)
        var tieBytes = Data()
        tieBytes.appendBE(tieBreaker)
        appendAttribute(role == .controlling ? 0x802A : 0x8029, tieBytes, to: &attributes)
        if useCandidate { appendAttribute(0x0025, Data(), to: &attributes) }

        let integrityLength = attributes.count + 24
        var integrityInput = header(type: 0x0001, length: integrityLength, transactionID: transactionID)
        integrityInput.append(attributes)
        let key = SymmetricKey(data: Data(password.utf8))
        let mac = HMAC<Insecure.SHA1>.authenticationCode(for: integrityInput, using: key)
        let integrityValue = Data(mac)
        appendAttribute(messageIntegrity, integrityValue, to: &attributes)

        let finalLength = attributes.count + 8
        var fingerprintInput = header(type: 0x0001, length: finalLength, transactionID: transactionID)
        fingerprintInput.append(attributes)
        let crc = crc32(fingerprintInput) ^ 0x5354554e
        var fingerprintValue = Data()
        fingerprintValue.appendBE(crc)
        appendAttribute(fingerprint, fingerprintValue, to: &attributes)

        var packet = header(type: 0x0001, length: attributes.count, transactionID: transactionID)
        packet.append(attributes)
        return ICESTUNRequest(transactionID: transactionID, bytes: packet)
    }

    public static func validateBindingSuccess(
        _ packet: Data,
        transactionID: Data,
        password: String
    ) throws {
        guard packet.count >= 20, packet.read16(0) == 0x0101,
              packet.read32(4) == cookie,
              packet.subdata(in: 8..<20) == transactionID,
              Int(packet.read16(2)) == packet.count - 20,
              (packet.count - 20) % 4 == 0 else {
            throw ICESTUNError.malformedMessage
        }
        var cursor = 20
        var integrityRange: Range<Int>?
        var fingerprintRange: Range<Int>?
        while cursor + 4 <= packet.count {
            let kind = packet.read16(cursor)
            let length = Int(packet.read16(cursor + 2))
            let start = cursor + 4
            let end = start + length
            guard end <= packet.count else { throw ICESTUNError.malformedMessage }
            if kind == messageIntegrity { integrityRange = start..<end }
            if kind == fingerprint { fingerprintRange = start..<end }
            cursor = start + ((length + 3) & ~3)
        }
        guard let integrity = integrityRange, integrity.count == 20 else {
            throw ICESTUNError.missingIntegrity
        }
        guard let fingerprintValue = fingerprintRange, fingerprintValue.count == 4 else {
            throw ICESTUNError.missingFingerprint
        }

        let integrityAttributeStart = integrity.lowerBound - 4
        var authenticated = Data(packet.prefix(integrityAttributeStart))
        authenticated[2] = UInt8(((integrityAttributeStart + 24 - 20) >> 8) & 0xff)
        authenticated[3] = UInt8((integrityAttributeStart + 24 - 20) & 0xff)
        let key = SymmetricKey(data: Data(password.utf8))
        let expected = Data(HMAC<Insecure.SHA1>.authenticationCode(for: authenticated, using: key))
        guard constantTimeEqual(expected, packet.subdata(in: integrity)) else {
            throw ICESTUNError.invalidIntegrity
        }

        let fingerprintStart = fingerprintValue.lowerBound - 4
        var fingerprintInput = Data(packet.prefix(fingerprintStart))
        fingerprintInput[2] = UInt8(((packet.count - 20) >> 8) & 0xff)
        fingerprintInput[3] = UInt8((packet.count - 20) & 0xff)
        let expectedCRC = crc32(fingerprintInput) ^ 0x5354554e
        guard packet.read32(fingerprintValue.lowerBound) == expectedCRC else {
            throw ICESTUNError.invalidFingerprint
        }
    }

    private static func header(type: UInt16, length: Int, transactionID: Data) -> Data {
        var result = Data()
        result.appendBE(type)
        result.appendBE(UInt16(length))
        result.appendBE(cookie)
        result.append(transactionID)
        return result
    }

    private static func appendAttribute(_ type: UInt16, _ value: Data, to data: inout Data) {
        data.appendBE(type)
        data.appendBE(UInt16(value.count))
        data.append(value)
        let padding = (4 - value.count % 4) % 4
        if padding > 0 { data.append(contentsOf: repeatElement(UInt8(0), count: padding)) }
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffffffff
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 { crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1 }
        }
        return crc ^ 0xffffffff
    }

    private static func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        var difference: UInt8 = 0
        for index in lhs.indices { difference |= lhs[index] ^ rhs[index] }
        return difference == 0
    }
}

private extension Data {
    mutating func appendBE(_ value: UInt16) {
        append(UInt8(value >> 8)); append(UInt8(value & 0xff))
    }
    mutating func appendBE(_ value: UInt32) {
        append(UInt8((value >> 24) & 0xff)); append(UInt8((value >> 16) & 0xff))
        append(UInt8((value >> 8) & 0xff)); append(UInt8(value & 0xff))
    }
    mutating func appendBE(_ value: UInt64) {
        for shift in stride(from: 56, through: 0, by: -8) { append(UInt8((value >> UInt64(shift)) & 0xff)) }
    }
    func read16(_ offset: Int) -> UInt16 { (UInt16(self[offset]) << 8) | UInt16(self[offset + 1]) }
    func read32(_ offset: Int) -> UInt32 {
        (UInt32(self[offset]) << 24) | (UInt32(self[offset + 1]) << 16) |
        (UInt32(self[offset + 2]) << 8) | UInt32(self[offset + 3])
    }
}
