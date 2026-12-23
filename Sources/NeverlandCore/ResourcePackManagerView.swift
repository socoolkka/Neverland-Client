import SwiftUI
import UniformTypeIdentifiers

public struct ResourcePackManagerView: View {
    @StateObject private var store = ResourcePackStore()
    @State private var isImporterPresented = false
    @State private var importError: String?

    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.078)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                header

                Button {
                    isImporterPresented = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus.square.on.square")
                            .font(.system(size: 22, weight: .semibold))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Import Resource Pack")
                                .font(.headline)
                            Text("MCpack, MCaddon, ZIP")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.58))
                        }
                        Spacer()
                        Image(systemName: "folder")
                            .font(.title3)
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .background(Color.white.opacity(0.075))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)

                if store.packs.isEmpty {
                    emptyState
                } else {
                    packList
                }

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .navigationTitle("Resource Packs")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true,
            onCompletion: handleImport
        )
        .alert(
            "Import failed",
            isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "The selected file could not be imported.")
        }
    }

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 5) {
                Text("YOUR LIBRARY")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.45))
                Text("Resource Packs")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer()
            Text("\(store.packs.count) PACKS")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundStyle(.white.opacity(0.7))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "shippingbox")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.white.opacity(0.5))
            Text("No resource packs yet")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Import a .mcpack, .mcaddon, or .zip file from the Files app.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
    }

    private var packList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(store.packs) { pack in
                    packRow(pack)
                }
            }
        }
    }

    private func packRow(_ pack: ResourcePackDescriptor) -> some View {
        HStack(spacing: 12) {
            Image(systemName: pack.fileType == .zip ? "archivebox" : "shippingbox")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 42, height: 42)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text(pack.fileName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(pack.fileType.rawValue.uppercased())
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.45))
            }

            Spacer(minLength: 4)

            ShareLink(item: store.fileURL(for: pack)) {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(8)
            }

            Toggle(
                "Enabled",
                isOn: Binding(
                    get: { pack.isEnabled },
                    set: { store.setEnabled($0, for: pack.id) }
                )
            )
            .labelsHidden()
            .tint(.green)
            .scaleEffect(0.85)
        }
        .padding(12)
        .background(Color.white.opacity(0.065))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contextMenu {
            Button(role: .destructive) {
                store.delete(pack)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            for url in urls {
                do {
                    try store.importFile(from: url)
                } catch {
                    importError = error.localizedDescription
                    break
                }
            }
        case .failure(let error):
            importError = error.localizedDescription
        }
    }
}
