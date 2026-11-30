import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    enum Status: Equatable {
        case idle
        case converting(String)
        case saved(URL)
        case failed(String)
    }

    static let innerRatio: CGFloat = 0.5

    @Published private(set) var file: URL?
    @Published private(set) var fileType: UTType?
    @Published var previewType: UTType?      // guessed while a file is hovering
    @Published var hoverIndex: Int?
    @Published var isTargeted = false
    @Published private(set) var status: Status = .idle

    var formats: [TargetFormat] {
        guard let type = previewType ?? fileType else { return [] }
        return Formats.targets(for: type)
    }

    var isBusy: Bool {
        if case .converting = status { return true }
        return false
    }

    var title: String {
        if isTargeted { return formats.isEmpty ? "Drop it" : "Pick a format" }
        return file?.lastPathComponent ?? "Drop a file"
    }

    var subtitle: String {
        if isTargeted { return formats.isEmpty ? "Release anywhere on the wheel" : "Release on a slice" }
        if file == nil { return "Drag one from Finder onto the wheel" }
        return formats.isEmpty ? "This file type isn't supported yet" : "Click a slice, or drop another file"
    }

    func load(_ url: URL, convertTo chosen: TargetFormat?) {
        file = url
        fileType = Formats.contentType(of: url)
        previewType = nil
        status = .idle
        // Only honour the slice if it's valid for the real file type.
        if let chosen, formats.contains(chosen) { convert(to: chosen) }
    }

    func convert(to format: TargetFormat) {
        guard let source = file, !isBusy else { return }
        status = .converting(format.label)

        Task {
            let temp = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(format.ext)
            do {
                try await Converter.convert(source, to: format, output: temp)

                let name = source.deletingPathExtension().lastPathComponent + "." + format.ext
                guard let dest = await askWhereToSave(name: name, type: format.type, near: source) else {
                    try? FileManager.default.removeItem(at: temp)
                    status = .idle
                    return
                }
                if FileManager.default.fileExists(atPath: dest.path) {
                    try FileManager.default.removeItem(at: dest)
                }
                try FileManager.default.moveItem(at: temp, to: dest)
                status = .saved(dest)
            } catch {
                try? FileManager.default.removeItem(at: temp)
                status = .failed(error.localizedDescription)
            }
        }
    }

    /// Shows the Save dialog on the main thread and waits for the person's choice.
    nonisolated private func askWhereToSave(name: String, type: UTType, near source: URL) async -> URL? {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                let panel = NSSavePanel()
                panel.nameFieldStringValue = name
                panel.directoryURL = source.deletingLastPathComponent()
                panel.allowedContentTypes = [type]
                panel.canCreateDirectories = true
                panel.begin { response in
                    continuation.resume(returning: response == .OK ? panel.url : nil)
                }
            }
        }   // line 96
    }       // line 97 – ends askWhereToSave
}           // line 98 – ends class AppModel  ← add this

/// Handles the drag from Finder: …
        

/// Handles the drag from Finder: highlights the slice under the cursor and
/// converts straight away if the file is released on one.
struct WheelDropDelegate: DropDelegate {
    let model: AppModel
    let size: CGFloat

    private static let ignoredTypes: Set<UTType> = [.plainText, .utf8PlainText, .utf16PlainText, .text]

    func validateDrop(info: DropInfo) -> Bool {
        !model.isBusy && info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        model.isTargeted = true
        // Finder often advertises the file's real type; use it to fill the wheel early.
        model.previewType = info.itemProviders(for: [.fileURL]).first?
            .registeredTypeIdentifiers
            .compactMap { UTType($0) }
            .filter { !$0.conforms(to: .url) && !Self.ignoredTypes.contains($0) }
            .first { Formats.category(for: $0) != .unknown }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        model.hoverIndex = slice(at: info.location)
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        model.isTargeted = false
        model.hoverIndex = nil
        model.previewType = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        let shown = model.formats
        let chosen = slice(at: info.location).map { shown[$0] }
        model.isTargeted = false
        model.hoverIndex = nil

        guard let provider = info.itemProviders(for: [.fileURL]).first else { return false }
        _ = provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            var url: URL?
            if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else if let fileURL = item as? URL {
                url = fileURL
            }
            Task { @MainActor in
                if let url {
                    model.load(url, convertTo: chosen)
                } else {
                    model.previewType = nil
                }
            }
        }
        return true
    }

    private func slice(at point: CGPoint) -> Int? {
        let count = model.formats.count
        let dx = point.x - size / 2
        let dy = point.y - size / 2
        let distance = hypot(dx, dy)
        guard count > 0,
              distance > size / 2 * AppModel.innerRatio,
              distance <= size / 2 else { return nil }

        var degrees = Double(atan2(dy, dx)) * 180 / .pi + 90   // 0 = 12 o'clock
        if degrees < 0 { degrees += 360 }
        return min(Int(degrees / (360 / Double(count))), count - 1)
    }
}
