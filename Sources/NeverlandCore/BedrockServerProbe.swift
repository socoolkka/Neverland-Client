import Foundation

public struct BedrockServerInfo: Decodable, Equatable, Sendable {
    public let name: String
    public let protocolVersion: Int
    public let version: String
    public let level: String
    public let players: Int
    public let maxPlayers: Int
    public let gameType: Int

    enum CodingKeys: String, CodingKey {
        case name
        case protocolVersion = "protocol"
        case version
        case level
        case players
        case maxPlayers
        case gameType
    }

    public init(
        name: String,
        protocolVersion: Int,
        version: String,
        level: String,
        players: Int,
        maxPlayers: Int,
        gameType: Int
    ) {
        self.name = name
        self.protocolVersion = protocolVersion
        self.version = version
        self.level = level
        self.players = players
        self.maxPlayers = maxPlayers
        self.gameType = gameType
    }
}

public enum BedrockServerProbeError: Error, Equatable {
    case invalidURL
    case unsupportedServer
    case invalidResponse
    case httpStatus(Int)
    case invalidServerInfo
}

public struct BedrockServerProbe: Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func inspect(signalingServerURL: URL) async throws -> BedrockServerInfo {
        guard
            let scheme = signalingServerURL.scheme?.lowercased(),
            scheme == "https" || scheme == "http",
            signalingServerURL.host != nil
        else {
            throw BedrockServerProbeError.invalidURL
        }

        let endpoint = signalingServerURL
            .appendingPathComponent("v1")
            .appendingPathComponent("join")

        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw BedrockServerProbeError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 404 || http.statusCode == 405 {
                throw BedrockServerProbeError.unsupportedServer
            }
            throw BedrockServerProbeError.httpStatus(http.statusCode)
        }

        do {
            let info = try JSONDecoder().decode(BedrockServerInfo.self, from: data)
            guard
                !info.name.isEmpty,
                info.protocolVersion > 0,
                info.players >= 0,
                info.maxPlayers >= 0,
                info.players <= info.maxPlayers
            else {
                throw BedrockServerProbeError.invalidServerInfo
            }
            return info
        } catch let error as BedrockServerProbeError {
            throw error
        } catch {
            throw BedrockServerProbeError.invalidServerInfo
        }
    }
}
