import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var model = AppModel()
    private let size: CGFloat = 380

    var body: some View {
        VStack(spacing: 24) {
            FormatWheel(
                formats: model.formats,
                highlighted: model.hoverIndex,
                size: size,
                innerRatio: AppModel.innerRatio,
                title: model.title,
                subtitle: model.subtitle,
                isTargeted: model.isTargeted,
                isEnabled: !model.isBusy,
                onSelect: { model.convert(to: $0) }
            )
            .onDrop(of: [.fileURL], delegate: WheelDropDelegate(model: model, size: size))

            statusLine
                .frame(height: 44)
        }
        .padding(32)
        .frame(minWidth: size + 64, minHeight: size + 140)
    }

    @ViewBuilder
    private var statusLine: some View {
        switch model.status {
        case .idle:
            EmptyView()
        case .converting(let label):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Converting to \(label)…")
            }
        case .saved(let url):
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text("Saved \(url.lastPathComponent)").lineLimit(1)
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            }
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .lineLimit(2)
        }
    }
}
