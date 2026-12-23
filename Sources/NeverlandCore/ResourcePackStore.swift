import Foundation
import Combine

@MainActor
public final class ResourcePackStore: ObservableObject {
    @Published public private(set) var packs: [ResourcePackDescriptor] = []

    private let fileManager: FileManager
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        loadSavedPacks()
    }

    public func importFile(from sourceURL: URL) throws {
        let didStartAccessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        var descriptor = try ResourcePackImportPolicy.descriptor(for: sourceURL.lastPathComponent)
        descriptor.metadata = try? ResourcePackArchiveInspector.inspect(
            fileURL: sourceURL,
            fileType: descriptor.fileType
        )

        let directory = try packsDirectory()
        let destinationName = descriptor.id.uuidString + "." + descriptor.fileType.rawValue
        let destinationURL = directory.appendingPathComponent(destinationName)

        try fileManager.copyItem(at: sourceURL, to: destinationURL)
        packs.append(descriptor)
        do {
            try saveIndex()
        } catch {
            packs.removeAll { $0.id == descriptor.id }
            try? fileManager.removeItem(at: destinationURL)
            throw error
        }
    }

    public func setEnabled(_ enabled: Bool, for id: UUID) {
        guard let index = packs.firstIndex(where: { $0.id == id }) else { return }
        packs[index].isEnabled = enabled
        try? saveIndex()
    }

    public func delete(_ pack: ResourcePackDescriptor) {
        let fileURL = fileURL(for: pack)
        try? fileManager.removeItem(at: fileURL)
        packs.removeAll { $0.id == pack.id }
        try? saveIndex()
    }

    public func fileURL(for pack: ResourcePackDescriptor) -> URL {
        let fileName = pack.id.uuidString + "." + pack.fileType.rawValue
        return (try? packsDirectory()).map { $0.appendingPathComponent(fileName) }
            ?? fileManager.temporaryDirectory.appendingPathComponent(fileName)
    }

    private func packsDirectory() throws -> URL {
        let documents = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = documents.appendingPathComponent("NeverlandResourcePacks", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func indexURL() throws -> URL {
        try packsDirectory().appendingPathComponent("packs.json")
    }

    private func loadSavedPacks() {
        guard
            let url = try? indexURL(),
            let data = try? Data(contentsOf: url),
            let saved = try? decoder.decode([ResourcePackDescriptor].self, from: data)
        else {
            packs = []
            return
        }

        packs = saved.filter { fileManager.fileExists(atPath: fileURL(for: $0).path) }
    }

    private func saveIndex() throws {
        let data = try encoder.encode(packs)
        try data.write(to: indexURL(), options: .atomic)
    }
}
