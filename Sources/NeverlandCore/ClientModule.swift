import Foundation

public protocol ClientModule: Identifiable {
    var id: String { get }
    var displayName: String { get }
    var isEnabled: Bool { get set }
}

public struct BasicModule: ClientModule, Equatable {
    public let id: String
    public let displayName: String
    public var isEnabled: Bool

    public init(id: String, displayName: String, isEnabled: Bool = false) {
        self.id = id
        self.displayName = displayName
        self.isEnabled = isEnabled
    }
}

public struct ModuleRegistry {
    private(set) public var modules: [BasicModule] = []

    public init() {}

    public mutating func register(_ module: BasicModule) throws {
        guard !modules.contains(where: { $0.id == module.id }) else {
            throw ModuleRegistryError.duplicateIdentifier(module.id)
        }
        modules.append(module)
    }

    public mutating func setEnabled(_ enabled: Bool, for id: String) throws {
        guard let index = modules.firstIndex(where: { $0.id == id }) else {
            throw ModuleRegistryError.moduleNotFound(id)
        }
        modules[index].isEnabled = enabled
    }
}

public enum ModuleRegistryError: Error, Equatable {
    case duplicateIdentifier(String)
    case moduleNotFound(String)
}
