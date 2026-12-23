import Foundation

public enum BedrockTransport: String, Codable, CaseIterable, Sendable {
    case netherNet
    case legacyRakNet
}

public struct BedrockEndpoint: Equatable, Codable, Sendable {
    public let host: String
    public let port: UInt16

    public init(host: String, port: Int = 19132) throws {
        let normalizedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedHost.isEmpty, !normalizedHost.contains(where: { $0.isWhitespace }) else {
            throw BedrockEndpointError.invalidHost
        }
        guard (1...Int(UInt16.max)).contains(port) else {
            throw BedrockEndpointError.invalidPort(port)
        }

        self.host = normalizedHost
        self.port = UInt16(port)
    }
}

public enum BedrockEndpointError: Error, Equatable {
    case invalidHost
    case invalidPort(Int)
}

public struct BedrockProxyConfiguration: Equatable, Codable, Sendable {
    public let endpoint: BedrockEndpoint
    public let transport: BedrockTransport

    public init(endpoint: BedrockEndpoint, transport: BedrockTransport = .netherNet) {
        self.endpoint = endpoint
        self.transport = transport
    }
}

public enum BedrockProxyRuntimeState: Equatable, Sendable {
    case idle
    case preparing
    case running
    case failed(String)
}

public protocol BedrockProxyRuntime: Sendable {
    func start(configuration: BedrockProxyConfiguration) async throws
    func stop() async
}

public enum BedrockProxyPlatformSupport {
    public static let requiresNetworkExtensionEntitlement = true
    public static let canSilentlyInterceptAnotherAppsTraffic = false
    public static let packetTunnelCanHostALocalProxy = false
}

public enum BedrockTransportPolicy {
    public static let preferredTransport: BedrockTransport = .netherNet
}
