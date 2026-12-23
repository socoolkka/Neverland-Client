import Foundation

public enum ResourcePackFileType: String, CaseIterable, Codable {
    case mcpack
    case mcaddon
    case zip
}

public struct ResourcePackDescriptor: Identifiable, Equatable, Codable {
    public let id: UUID
    public let fileName: String
    public let fileType: ResourcePackFileType
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        fileName: String,
        fileType: ResourcePackFileType,
        isEnabled: Bool = false
    ) {
        self.id = id
        self.fileName = fileName
        self.fileType = fileType
        self.isEnabled = isEnabled
    }
}

public enum ResourcePackImportError: Error, Equatable {
    case unsupportedFileType(String)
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
