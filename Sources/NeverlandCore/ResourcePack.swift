import Foundation

public enum ResourcePackFileType: String, CaseIterable, Codable {
    case mcpack
    case mcaddon
    case zip
}

public struct ResourcePackMetadata: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let name: String
    public let packDescription: String
    public let version: [Int]
    public let minEngineVersion: [Int]?

    public init(
        id: String,
        name: String,
        packDescription: String,
        version: [Int],
        minEngineVersion: [Int]? = nil
    ) {
        self.id = id
        self.name = name
        self.packDescription = packDescription
        self.version = version
        self.minEngineVersion = minEngineVersion
    }

    public var versionLabel: String {
        version.map(String.init).joined(separator: ".")
    }
}

public struct ResourcePackDescriptor: Identifiable, Equatable, Codable {
    public let id: UUID
    public let fileName: String
    public let fileType: ResourcePackFileType
    public var isEnabled: Bool
    public var metadata: [ResourcePackMetadata]?

    public init(
        id: UUID = UUID(),
        fileName: String,
        fileType: ResourcePackFileType,
        isEnabled: Bool = false,
        metadata: [ResourcePackMetadata]? = nil
    ) {
        self.id = id
        self.fileName = fileName
        self.fileType = fileType
        self.isEnabled = isEnabled
        self.metadata = metadata
    }
}

public enum ResourcePackImportError: Error, Equatable {
    case unsupportedFileType(String)
    case invalidManifest
    case missingManifest
    case archiveTooLarge
}

public enum ResourcePackImportPolicy {
    public static func descriptor(for fileName: String) throws -> ResourcePackDescriptor {
        let ext = URL(fileURLWithPath: fileName).pathExtension.lowercased()
        guard let type = ResourcePackFileType(rawValue: ext) else {
            throw ResourcePackImportError.unsupportedFileType(ext)
        }
        return ResourcePackDescriptor(fileName: fileName, fileType: type)
    }
}

public enum ResourcePackManifestParser {
    public static func parse(_ data: Data) throws -> ResourcePackMetadata {
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let header = root["header"] as? [String: Any],
            let uuid = header["uuid"] as? String,
            UUID(uuidString: uuid) != nil,
            let name = header["name"] as? String,
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            let version = integerArray(header["version"])
        else {
            throw ResourcePackImportError.invalidManifest
        }

        let description = header["description"] as? String ?? ""
        let minEngineVersion = integerArray(header["min_engine_version"])

        return ResourcePackMetadata(
            id: uuid,
            name: name,
            packDescription: description,
            version: version,
            minEngineVersion: minEngineVersion
        )
    }

    private static func integerArray(_ value: Any?) -> [Int]? {
        guard let values = value as? [Any], !values.isEmpty else { return nil }
        let integers = values.compactMap { item -> Int? in
            if let number = item as? NSNumber { return number.intValue }
            if let string = item as? String { return Int(string) }
            return nil
        }
        return integers.count == values.count ? integers : nil
    }
}
