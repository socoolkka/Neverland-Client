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


    func testNetherNetSignalingSessionCollectsOfferAndCandidates() throws {
        var session = NetherNetSignalingSession()
        try session.receive(NetherNetSignal(
            kind: .connectRequest,
            connectionID: 77,
            payload: "v=0\\r\\na=ice-ufrag:remote"
        ))
        XCTAssertEqual(session.state, .offerReceived(connectionID: 77))
        XCTAssertEqual(session.remoteOffer, "v=0\\r\\na=ice-ufrag:remote")

        try session.receive(NetherNetSignal(
            kind: .candidateAdd,
            connectionID: 77,
            payload: "candidate:1 1 udp 100 192.0.2.1 5000 typ host"
        ))
        XCTAssertEqual(session.remoteCandidates.count, 1)
    }

    func testNetherNetSignalingSessionAcceptsAnswerAndError() throws {
        var session = NetherNetSignalingSession()
        try session.receive(NetherNetSignal(kind: .connectRequest, connectionID: 9, payload: "offer"))
        try session.receive(NetherNetSignal(kind: .connectResponse, connectionID: 9, payload: "answer"))
        XCTAssertEqual(session.state, .answerReceived(connectionID: 9))
        XCTAssertEqual(session.remoteAnswer, "answer")

        try session.receive(NetherNetSignal(kind: .connectError, connectionID: 9, payload: "13"))
        XCTAssertEqual(session.state, .failed(connectionID: 9, code: "13"))
    }

    func testNetherNetSignalingSessionRejectsSignalsForAnotherConnection() throws {
        var session = NetherNetSignalingSession()
        XCTAssertThrowsError(try session.receive(
            NetherNetSignal(kind: .candidateAdd, connectionID: 1, payload: "candidate")
        ))
        try session.receive(NetherNetSignal(kind: .connectRequest, connectionID: 2, payload: "offer"))
        XCTAssertThrowsError(try session.receive(
            NetherNetSignal(kind: .connectResponse, connectionID: 3, payload: "answer")
        ))
    }

    func testNetherNetSignalingSessionResetsAllPeerState() throws {
        var session = NetherNetSignalingSession()
        try session.receive(NetherNetSignal(kind: .connectRequest, connectionID: 5, payload: "offer"))
        try session.receive(NetherNetSignal(kind: .candidateAdd, connectionID: 5, payload: "candidate"))
        session.reset()
        XCTAssertEqual(session.state, .idle)
        XCTAssertNil(session.connectionID)
        XCTAssertNil(session.remoteOffer)
        XCTAssertTrue(session.remoteCandidates.isEmpty)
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


    func testNetherNetProtocolTargetsLatestStableBedrockVersion() {
        XCTAssertEqual(NetherNetProtocol.gameVersion, "1.26.71")
        XCTAssertEqual(NetherNetProtocol.protocolVersion, 2259)
    }

    func testNetherNetUnfragmentedReliableFrameRoundTrips() throws {
        let message = Data("bedrock-packet".utf8)
        var receiver = NetherNetDataFramer(channel: .reliable)
        XCTAssertEqual(try receiver.receive(NetherNetDataFramer.frame(message)), message)
    }

    func testNetherNetReliableFragmentsReassembleInCountdownOrder() throws {
        var receiver = NetherNetDataFramer(channel: .reliable)
        XCTAssertNil(try receiver.receive(Data([2]) + Data("part-1".utf8)))
        XCTAssertNil(try receiver.receive(Data([1]) + Data("part-2".utf8)))
        XCTAssertEqual(
            try receiver.receive(Data([0]) + Data("part-3".utf8)),
            Data("part-1part-2part-3".utf8)
        )
    }

    func testNetherNetReliableFragmentSequenceMustCountDown() throws {
        var receiver = NetherNetDataFramer(channel: .reliable)
        XCTAssertNil(try receiver.receive(Data([2, 0x41])))
        XCTAssertThrowsError(try receiver.receive(Data([0, 0x42]))) { error in
            XCTAssertEqual(
                error as? NetherNetFramingError,
                .invalidFragmentSequence(expected: 1, received: 0)
            )
        }
    }

    func testNetherNetUnreliableChannelRejectsFragments() {
        var receiver = NetherNetDataFramer(channel: .unreliable)
        XCTAssertThrowsError(try receiver.receive(Data([1, 0x41]))) { error in
            XCTAssertEqual(error as? NetherNetFramingError, .unreliableFragment)
        }
    }

    func testNetherNetFramerEnforcesMessageSizeLimit() throws {
        var receiver = NetherNetDataFramer(channel: .reliable, maximumMessageSize: 4)
        XCTAssertThrowsError(try receiver.receive(Data([0]) + Data("12345".utf8))) { error in
            XCTAssertEqual(error as? NetherNetFramingError, .messageTooLarge(limit: 4))
        }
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
    func testICECandidateParsesHostCandidate() throws {
        let candidate = try ICECandidate.parse(
            "candidate:1 1 udp 2130706431 192.168.1.20 5000 typ host"
        )
        XCTAssertEqual(candidate.foundation, "1")
        XCTAssertEqual(candidate.component, 1)
        XCTAssertEqual(candidate.transport, "udp")
        XCTAssertEqual(candidate.priority, 2130706431)
        XCTAssertEqual(candidate.address, "192.168.1.20")
        XCTAssertEqual(candidate.port, 5000)
        XCTAssertEqual(candidate.type, .host)
    }

    func testICEChecklistOrdersAndAdvancesPairState() throws {
        let localA = try ICECandidate.parse("candidate:1 1 udp 200 192.0.2.1 5000 typ host")
        let localB = try ICECandidate.parse("candidate:2 1 udp 100 192.0.2.2 5001 typ host")
        let remote = try ICECandidate.parse("candidate:3 1 udp 150 198.51.100.1 6000 typ srflx")
        var checklist = try ICEChecklist(local: [localA, localB], remote: [remote])
        XCTAssertEqual(checklist.pairs.count, 2)
        XCTAssertGreaterThan(checklist.pairs[0].priority, checklist.pairs[1].priority)
        XCTAssertEqual(checklist.pairs[0].state, .frozen)

        checklist.markNextPairWaiting()
        XCTAssertEqual(checklist.pairs[0].state, .waiting)
        checklist.beginNextCheck()
        XCTAssertEqual(checklist.pairs[0].state, .inProgress)
        checklist.completeNextCheck(succeeded: true)
        XCTAssertEqual(checklist.pairs[0].state, .succeeded)
    }

    func testICECandidateRejectsInvalidPortAndComponent() {
        XCTAssertThrowsError(try ICECandidate.parse("candidate:1 1 udp 100 192.0.2.1 0 typ host"))
        XCTAssertThrowsError(try ICECandidate.parse("candidate:1 3 udp 100 192.0.2.1 5000 typ host"))
    }


    func testSTUNBindingRequestHasRFC5389Header() throws {
        let transactionID = Data((0..<12).map(UInt8.init))
        let request = try STUNMessage.bindingRequest(transactionID: transactionID)
        XCTAssertEqual(request.count, 20)
        XCTAssertEqual(Array(request.prefix(2)), [0x00, 0x01])
        XCTAssertEqual(Array(request[4..<8]), [0x21, 0x12, 0xA4, 0x42])
        XCTAssertEqual(request.subdata(in: 8..<20), transactionID)
    }

    func testSTUNXorMappedAddressRoundTrips() throws {
        let transactionID = Data((0..<12).map { UInt8($0 + 1) })
        let encoded = try STUNMessage.bindingSuccess(
            transactionID: transactionID,
            mappedAddress: "203.0.113.9",
            mappedPort: 54321
        )
        let decoded = try STUNMessage.decode(encoded)
        XCTAssertEqual(decoded.type, .bindingSuccessResponse)
        XCTAssertEqual(decoded.transactionID, transactionID)
        XCTAssertEqual(decoded.xorMappedIPv4?.address, "203.0.113.9")
        XCTAssertEqual(decoded.xorMappedIPv4?.port, 54321)
    }

    func testSTUNDecoderRejectsIncorrectMessageLength() throws {
        let transactionID = Data(repeating: 7, count: 12)
        var encoded = try STUNMessage.bindingRequest(transactionID: transactionID)
        encoded[3] = 4
        XCTAssertThrowsError(try STUNMessage.decode(encoded))
    }

    func testSTUNDecoderRejectsTruncatedHeader() {
        XCTAssertThrowsError(try STUNMessage.decode(Data([0x00, 0x01, 0x00])))
    }

    func testICESTUNRequestContainsBindingHeaderAndTransactionID() throws {
        let transaction = Data((0..<12).map(UInt8.init))
        let request = try ICESTUNCodec.makeBindingRequest(
            username: "remote:local",
            password: "remote-password",
            priority: 123456,
            role: .controlling,
            tieBreaker: 987654,
            transactionID: transaction
        )
        XCTAssertEqual(request.transactionID, transaction)
        XCTAssertEqual(request.bytes.count % 4, 0)
        XCTAssertEqual(request.bytes[0], 0)
        XCTAssertEqual(request.bytes[1], 1)
        XCTAssertEqual(request.bytes.subdata(in: 8..<20), transaction)
        XCTAssertEqual(Int(request.bytes[2]) * 256 + Int(request.bytes[3]), request.bytes.count - 20)
    }

    func testICESTUNRequestRejectsMissingCredentials() {
        XCTAssertThrowsError(try ICESTUNCodec.makeBindingRequest(
            username: "",
            password: "password",
            priority: 1,
            role: .controlled,
            tieBreaker: 1
        ))
    }

}
