import Foundation
import CryptoKit
import CommonCrypto

public enum NetherNetDiscoveryError: Error, Equatable {
    case invalidPacket
    case invalidChecksum
    case invalidPadding
    case unsupportedPacketType(UInt16)
    case encryptionFailed(Int32)
    case decryptionFailed(Int32)
}

public struct NetherNetDiscoveryPacket: Equatable, Sendable {
    public let type: UInt16
    public let senderID: UInt64
    public let version: UInt64
    public let body: Data

    public init(type: UInt16, senderID: UInt64, version: UInt64 = 1, body: Data = Data()) {
        self.type = type
        self.senderID = senderID
        self.version = version
        self.body = body
    }
}

public struct NetherNetServerCard: Equatable, Sendable {
    public let name: String
    public let protocolVersion: Int32
    public let version: String
    public let levelName: String
    public let players: Int32
    public let maxPlayers: Int32
    public let gameType: Int32
    public let nonce: String

    public init(
        name: String,
        protocolVersion: Int32,
        version: String,
        levelName: String,
        players: Int32,
        maxPlayers: Int32,
        gameType: Int32,
        nonce: String = UUID().uuidString
    ) {
        self.name = name
        self.protocolVersion = protocolVersion
        self.version = version
        self.levelName = levelName
        self.players = players
        self.maxPlayers = maxPlayers
        self.gameType = gameType
        self.nonce = nonce
    }

    public func encoded() -> Data {
        var data = Data([7])
        data.appendString(name)
        data.appendVarInt32(protocolVersion)
        data.appendString(version)
        data.appendString(levelName)
        data.appendVarInt32(players)
        data.appendVarInt32(maxPlayers)
        data.appendVarInt32(gameType)
        data.append(contentsOf: [0, 0, 1, 1])
        data.appendString(nonce)
        data.appendVarInt32(4)
        return data
    }
}

public enum NetherNetDiscoveryCodec {
    private static let applicationID: UInt64 = 0xdeadbeef
    private static let packetRequest: UInt16 = 0
    private static let packetResponse: UInt16 = 1
    private static let discoveryVersion: UInt64 = 1

    private static var key: Data {
        var littleEndianID = applicationID.littleEndian
        let bytes = withUnsafeBytes(of: &littleEndianID) { Data($0) }
        return Data(SHA256.hash(data: bytes))
    }

    public static func decode(_ sealedPacket: Data) throws -> NetherNetDiscoveryPacket {
        guard sealedPacket.count >= 48, (sealedPacket.count - 32).isMultiple(of: kCCBlockSizeAES128) else {
            throw NetherNetDiscoveryError.invalidPacket
        }

        let expectedMAC = Data(sealedPacket.prefix(32))
        let ciphertext = Data(sealedPacket.dropFirst(32))
        let plaintext = try crypt(ciphertext, operation: CCOperation(kCCDecrypt))
        guard plaintext.count >= 20 else { throw NetherNetDiscoveryError.invalidPacket }

        let payloadLength = Int(plaintext[plaintext.count - 1])
        guard payloadLength > 0, payloadLength <= kCCBlockSizeAES128, payloadLength <= plaintext.count else {
            throw NetherNetDiscoveryError.invalidPadding
        }
        let payload = Data(plaintext.dropLast(payloadLength))
        guard Data(HMAC<SHA256>.authenticationCode(for: payload, using: SymmetricKey(data: key))) == expectedMAC else {
            throw NetherNetDiscoveryError.invalidChecksum
        }

        var cursor = DataCursor(data: payload)
        let declaredLength = Int(try cursor.readUInt16())
        let type = try cursor.readUInt16()
        let sender = try cursor.readUInt64()
        let version = try cursor.readUInt64()
        guard declaredLength == payload.count - 2 else { throw NetherNetDiscoveryError.invalidPacket }
        return NetherNetDiscoveryPacket(
            type: type,
            senderID: sender,
            version: version,
            body: try cursor.readRemaining()
        )
    }

    public static func encode(_ packet: NetherNetDiscoveryPacket) throws -> Data {
        var payload = Data()
        payload.appendUInt16(UInt16(20 + packet.body.count))
        payload.appendUInt16(packet.type)
        payload.appendUInt64(packet.senderID)
        payload.appendUInt64(packet.version)
        payload.append(packet.body)

        let mac = Data(HMAC<SHA256>.authenticationCode(for: payload, using: SymmetricKey(data: key)))
        let encrypted = try crypt(payload, operation: CCOperation(kCCEncrypt))
        return mac + encrypted
    }

    public static func response(senderID: UInt64, card: NetherNetServerCard) throws -> Data {
        let cardHex = card.encoded().map { String(format: "%02x", $0) }.joined()
        let hexData = Data(cardHex.utf8)
        var body = Data()
        body.appendUInt32(UInt32(hexData.count))
        body.append(hexData)
        return try encode(NetherNetDiscoveryPacket(type: packetResponse, senderID: senderID, body: body))
    }

    public static func isDiscoveryRequest(_ packet: NetherNetDiscoveryPacket) -> Bool {
        packet.type == packetRequest && packet.body.isEmpty
    }

    private static func crypt(_ input: Data, operation: CCOperation) throws -> Data {
        let outputCapacity = input.count + kCCBlockSizeAES128
        var output = Data(count: outputCapacity)
        var moved = 0

        let status = key.withUnsafeBytes { keyBytes in
            input.withUnsafeBytes { inputBytes in
                output.withUnsafeMutableBytes { outputBytes in
                    CCCrypt(
                        operation,
                        CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                        keyBytes.baseAddress,
                        key.count,
                        nil,
                        inputBytes.baseAddress,
                        input.count,
                        outputBytes.baseAddress,
                        outputCapacity,
                        &moved
                    )
                }
            }
        }

        guard status == kCCSuccess else {
            throw operation == CCOperation(kCCEncrypt)
                ? NetherNetDiscoveryError.encryptionFailed(status)
                : NetherNetDiscoveryError.decryptionFailed(status)
        }
        output.removeSubrange(moved..<output.count)
        return output
    }
}

private struct DataCursor {
    private let data: Data
    private var offset = 0

    init(data: Data) { self.data = data }

    mutating func readUInt16() throws -> UInt16 {
        guard offset + 2 <= data.count else { throw NetherNetDiscoveryError.invalidPacket }
        let value = UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
        offset += 2
        return value
    }

    mutating func readUInt64() throws -> UInt64 {
        guard offset + 8 <= data.count else { throw NetherNetDiscoveryError.invalidPacket }
        var value: UInt64 = 0
        for index in 0..<8 {
            value |= UInt64(data[offset + index]) << (index * 8)
        }
        offset += 8
        return value
    }

    mutating func readRemaining() throws -> Data {
        let value = Data(data.dropFirst(offset))
        offset = data.count
        return value
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }

    mutating func appendUInt32(_ value: UInt32) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }

    mutating func appendUInt64(_ value: UInt64) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }

    mutating func appendString(_ value: String) {
        let bytes = Data(value.utf8)
        appendUVarInt32(UInt32(bytes.count))
        append(bytes)
    }

    mutating func appendVarInt32(_ value: Int32) {
        let unsigned = value >= 0 ? UInt32(value) << 1 : ~((UInt32(bitPattern: value)) << 1)
        appendUVarInt32(unsigned)
    }

    mutating func appendUVarInt32(_ value: UInt32) {
        var remaining = value
        while remaining >= 0x80 {
            append(UInt8(remaining & 0x7f) | 0x80)
            remaining >>= 7
        }
        append(UInt8(remaining))
    }
}
