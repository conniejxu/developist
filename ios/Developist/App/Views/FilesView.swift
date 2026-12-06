import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Brand kit and uploads: logo, colors, fonts, photos, copy. Private to the client and the studio.
struct FilesView: View {
    let store: ProjectStore
    @Environment(\.openURL) private var openURL
    @State private var photos: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(upright: "Brand", italic: "files", size: 36)
                Text("Your logo (SVG, AI, or PDF is best), brand colors and fonts, photos, and any copy for the app. Only you and the studio can see these.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                HStack(spacing: 10) {
                    PhotosPicker(selection: $photos, maxSelectionCount: 20, matching: .images) {
                        Label("Photos", systemImage: "photo.on.rectangle")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Button { importing = true } label: { Label("Files", systemImage: "doc.badge.plus") }
                        .buttonStyle(SecondaryButtonStyle())
                }
                if busy { ProgressView("Uploading...").font(Theme.sans(13)) }
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }

                if store.files.isEmpty {
                    Text("No files yet.").font(Theme.sans(14)).foregroundStyle(Theme.graphite).padding(.top, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(store.files) { file in
                            Button { Task { await open(file) } } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: file.symbol).frame(width: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(file.displayName).font(Theme.sans(14, weight: .medium)).lineLimit(1)
                                        Text([Fmt.day(file.createdAt), file.sizeText].filter { !$0.isEmpty }.joined(separator: " · "))
                                            .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.up.right.square").foregroundStyle(Theme.graphite)
                                }
                                .padding(.vertical, 10)
                                .foregroundStyle(Theme.ink)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if file.id != store.files.last?.id { Divider().overlay(Theme.hairline) }
                        }
                    }
                    .card()
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: photos) { _, items in
            guard !items.isEmpty else { return }
            Task { await uploadPhotos(items) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { Task { await uploadFiles(urls) } }
        }
        .refreshable { await store.load() }
    }

    private func open(_ file: ProjectFile) async {
        do { openURL(try await API.shared.signedURL(project: store.project.id, name: file.name)) }
        catch { self.error = error.localizedDescription }
    }

    private func uploadPhotos(_ items: [PhotosPickerItem]) async {
        busy = true; error = nil; defer { busy = false; photos = [] }
        for (i, item) in items.enumerated() {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { continue }
                let type = item.supportedContentTypes.first ?? .jpeg
                let ext = type.preferredFilenameExtension ?? "jpg"
                try await store.upload(data, name: "photo-\(i + 1).\(ext)", type: type.preferredMIMEType ?? "image/jpeg")
            } catch { self.error = error.localizedDescription }
        }
    }

    private func uploadFiles(_ urls: [URL]) async {
        busy = true; error = nil; defer { busy = false }
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                if data.count > 50_000_000 { error = "\(url.lastPathComponent) is over 50 MB. Send a link in Messages instead."; continue }
                let type = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
                try await store.upload(data, name: url.lastPathComponent, type: type)
            } catch { self.error = error.localizedDescription }
        }
    }
}
