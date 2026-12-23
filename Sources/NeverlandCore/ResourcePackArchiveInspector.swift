import Foundation
import ZIPFoundation

public enum ResourcePackArchiveInspector {
    public static let maximumManifestSize = 1_048_576
    public static let maximumNestedArchiveSize = 100 * 1_048_576

    public static func inspect(fileURL: URL, fileType: ResourcePackFileType) throws -> [ResourcePackMetadata] {
        switch fileType {
        case .mcpack, .zip:
            return try inspectArchive(at: fileURL)
        case .mcaddon:
            return try inspectAddon(at: fileURL)
        }
    }

    private static func inspectArchive(at url: URL) throws -> [ResourcePackMetadata] {
        let archive = try Archive(url: url, accessMode: .read)
        let manifests = archive.filter {
            $0.type == .file && URL(fileURLWithPath: $0.path).lastPathComponent.lowercased() == "manifest.json"
        }

        var results: [ResourcePackMetadata] = []
        for entry in manifests {
            guard entry.uncompressedSize <= Int64(maximumManifestSize) else {
                throw ResourcePackImportError.archiveTooLarge
            }
            var data = Data()
            try archive.extract(entry) { chunk in
                guard data.count + chunk.count <= maximumManifestSize else {
                    throw ResourcePackImportError.archiveTooLarge
                }
                data.append(chunk)
            }
            results.append(try ResourcePackManifestParser.parse(data))
        }

        guard !results.isEmpty else { throw ResourcePackImportError.missingManifest }
        return results
    }

    private static func inspectAddon(at url: URL) throws -> [ResourcePackMetadata] {
        let archive = try Archive(url: url, accessMode: .read)
        let nestedPacks = archive.filter {
            $0.type == .file && URL(fileURLWithPath: $0.path).pathExtension.lowercased() == "mcpack"
        }

        var results: [ResourcePackMetadata] = []
        let temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("NeverlandAddon-(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

        for (index, entry) in nestedPacks.enumerated() {
            guard entry.uncompressedSize <= Int64(maximumNestedArchiveSize) else {
                throw ResourcePackImportError.archiveTooLarge
            }
            let nestedURL = temporaryDirectory.appendingPathComponent("(index).mcpack")
            _ = FileManager.default.createFile(atPath: nestedURL.path, contents: nil)
            let handle = try FileHandle(forWritingTo: nestedURL)
            defer { try? handle.close() }

            var written = 0
            try archive.extract(entry) { chunk in
                written += chunk.count
                guard written <= maximumNestedArchiveSize else {
                    throw ResourcePackImportError.archiveTooLarge
                }
                try handle.write(contentsOf: chunk)
            }
            try handle.close()
            results.append(contentsOf: try inspectArchive(at: nestedURL))
        }

        if results.isEmpty {
            return try inspectArchive(at: url)
        }
        return results
    }
}
