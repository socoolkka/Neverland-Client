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
}
