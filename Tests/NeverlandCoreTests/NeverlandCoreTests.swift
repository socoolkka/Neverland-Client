import XCTest
@testable import NeverlandCore

final class NeverlandCoreTests: XCTestCase {
    func testModuleCanBeRegisteredAndEnabled() throws {
        var registry = ModuleRegistry()
        try registry.register(BasicModule(id: "coordinates", displayName: "Coordinates"))
        try registry.setEnabled(true, for: "coordinates")
        XCTAssertEqual(registry.modules.first?.isEnabled, true)
    }

    func testDuplicateModuleIdentifiersAreRejected() throws {
        var registry = ModuleRegistry()
        try registry.register(BasicModule(id: "zoom", displayName: "Zoom"))
        XCTAssertThrowsError(try registry.register(BasicModule(id: "zoom", displayName: "Another Zoom")))
    }

    func testSupportedResourcePackExtensions() throws {
        XCTAssertEqual(try ResourcePackImportPolicy.descriptor(for: "Example.MCPACK").fileType, .mcpack)
        XCTAssertEqual(try ResourcePackImportPolicy.descriptor(for: "Addon.mcaddon").fileType, .mcaddon)
        XCTAssertEqual(try ResourcePackImportPolicy.descriptor(for: "Archive.zip").fileType, .zip)
    }

    func testUnsupportedResourcePackExtensionIsRejected() {
        XCTAssertThrowsError(try ResourcePackImportPolicy.descriptor(for: "notes.txt"))
    }

    func testResourcePackManifestParsing() throws {
        let json = """
        {
          "format_version": 2,
          "header": {
            "name": "Neverland Test Pack",
            "description": "A test resource pack",
            "uuid": "a3f4d4d2-1f10-4f2a-9c10-2f6c2a3b4d5e",
            "version": [1, 2, 3],
            "min_engine_version": [1, 20, 0]
          },
          "modules": []
        }
        """.data(using: .utf8)!

        let metadata = try ResourcePackManifestParser.parse(json)
        XCTAssertEqual(metadata.name, "Neverland Test Pack")
        XCTAssertEqual(metadata.versionLabel, "1.2.3")
        XCTAssertEqual(metadata.minEngineVersion, [1, 20, 0])
    }

    func testInvalidResourcePackManifestIsRejected() {
        let json = #"{"header":{"name":"Missing UUID","version":[1,0,0]}}"#.data(using: .utf8)!
        XCTAssertThrowsError(try ResourcePackManifestParser.parse(json))
    }


    func testNetherNetSignalParsesSDPOfferWithoutLosingWhitespace() throws {
        let sdp = "v=0\\r\\no=- 123 2 IN IP4 0.0.0.0\\r\\na=ice-ufrag:abc def\\r\\n"
        let signal = try NetherNetSignal.parse("CONNECTREQUEST 987 " + sdp)
        XCTAssertEqual(signal.kind, .connectRequest)
        XCTAssertEqual(signal.connectionID, 987)
        XCTAssertEqual(signal.payload, sdp)
        XCTAssertEqual(try NetherNetSignal.parse(signal.encoded), signal)
    }

    func testNetherNetSignalParsesCandidateAndError() throws {
        let candidate = try NetherNetSignal.parse("CANDIDATEADD 42 candidate:1 1 udp 123 192.168.1.2 5000 typ host")
        XCTAssertEqual(candidate.kind, .candidateAdd)
        XCTAssertEqual(candidate.payload, "candidate:1 1 udp 123 192.168.1.2 5000 typ host")

        let error = try NetherNetSignal.parse("CONNECTERROR 42 13")
        XCTAssertEqual(error.kind, .connectError)
        XCTAssertEqual(error.payload, "13")
    }

    func testNetherNetSignalRejectsMalformedEnvelope() {
        XCTAssertThrowsError(try NetherNetSignal.parse("CONNECTREQUEST"))
        XCTAssertThrowsError(try NetherNetSignal.parse("CONNECTREQUEST not-a-number offer"))
        XCTAssertThrowsError(try NetherNetSignal.parse("UNKNOWN 1 data"))
        XCTAssertThrowsError(try NetherNetSignal.parse("CONNECTREQUEST 1 "))
    }

    func testNetherNetDiscoveryRequestRoundTrips() throws {
        let request = NetherNetDiscoveryPacket(type: 0, senderID: 0x1234567890abcdef)
        let encoded = try NetherNetDiscoveryCodec.encode(request)
        let decoded = try NetherNetDiscoveryCodec.decode(encoded)
        XCTAssertEqual(decoded, request)
        XCTAssertTrue(NetherNetDiscoveryCodec.isDiscoveryRequest(decoded))
    }


    func testNetherNetSignalMessageRoundTrips() throws {
        let encoded = try NetherNetDiscoveryCodec.message(
            senderID: 10,
            recipientID: 20,
            text: "CONNECTREQUEST 123 offer"
        )
        let decoded = try NetherNetDiscoveryCodec.decode(encoded)
        XCTAssertEqual(decoded.type, 2)
        XCTAssertEqual(decoded.senderID, 10)
        XCTAssertEqual(decoded.recipientID, 20)
        XCTAssertEqual(decoded.message, "CONNECTREQUEST 123 offer")
    }

    func testNetherNetReliableSignalAndAcknowledgementRoundTrip() throws {
        let encoded = try NetherNetDiscoveryCodec.reliableMessage(
            senderID: 10,
            recipientID: 20,
            nonce: 30,
            sequence: 40,
            text: "CONNECTREQUEST 123 offer"
        )
        let decoded = try NetherNetDiscoveryCodec.decode(encoded)
        XCTAssertEqual(decoded.type, 3)
        XCTAssertEqual(decoded.senderID, 10)
        XCTAssertEqual(decoded.recipientID, 20)
        XCTAssertEqual(decoded.nonce, 30)
        XCTAssertEqual(decoded.sequence, 40)
        XCTAssertEqual(decoded.message, "CONNECTREQUEST 123 offer")

        let ack = try NetherNetDiscoveryCodec.acknowledgement(
            senderID: 20,
            recipientID: 10,
            nonce: 30,
            sequence: 40
        )
        let decodedAck = try NetherNetDiscoveryCodec.decode(ack)
        XCTAssertEqual(decodedAck.type, 4)
        XCTAssertEqual(decodedAck.senderID, 20)
        XCTAssertEqual(decodedAck.recipientID, 10)
        XCTAssertEqual(decodedAck.nonce, 30)
        XCTAssertEqual(decodedAck.sequence, 40)
    }

    func testNetherNetServerCardHasVersionSevenHeader() {
        let card = NetherNetServerCard(
            name: "Neverland",
            protocolVersion: 2259,
            version: "1.26.70",
            levelName: "Neverland World",
            players: 0,
            maxPlayers: 10,
            gameType: 0,
            nonce: "test-nonce"
        )
        XCTAssertEqual(card.encoded().first, 7)
    }

    func testBedrockServerInfoDecodesDocumentedNetherNetResponse() throws {
        let json = """
        {
          "name": "Test Server",
          "protocol": 2177,
          "version": "1.26.50",
          "level": "Bedrock level",
          "players": 2,
          "maxPlayers": 10,
          "gameType": 0
        }
        """.data(using: .utf8)!

        let info = try JSONDecoder().decode(BedrockServerInfo.self, from: json)
        XCTAssertEqual(info.name, "Test Server")
        XCTAssertEqual(info.protocolVersion, 2177)
        XCTAssertEqual(info.players, 2)
        XCTAssertEqual(info.maxPlayers, 10)
    }

    func testProxyConfigurationDefaultsToNetherNet() throws {
        let endpoint = try BedrockEndpoint(host: "play.example.net")
        let configuration = BedrockProxyConfiguration(endpoint: endpoint)
        XCTAssertEqual(configuration.transport, .netherNet)
        XCTAssertEqual(configuration.endpoint.port, 19132)
    }

    func testProxyEndpointTrimsWhitespaceAndAcceptsCustomPort() throws {
        let endpoint = try BedrockEndpoint(host: "  play.example.net  ", port: 25565)
        XCTAssertEqual(endpoint.host, "play.example.net")
        XCTAssertEqual(endpoint.port, 25565)
    }

    func testProxyEndpointRejectsInvalidValues() {
        XCTAssertThrowsError(try BedrockEndpoint(host: "   "))
        XCTAssertThrowsError(try BedrockEndpoint(host: "play.example.net", port: 0))
        XCTAssertThrowsError(try BedrockEndpoint(host: "play.example.net", port: 65536))
    }
}
