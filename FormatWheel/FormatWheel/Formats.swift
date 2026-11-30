import UniformTypeIdentifiers

enum FileCategory {
    case image, media, document, unknown
}

struct TargetFormat: Identifiable, Hashable {
    let ext: String
    let label: String
    var id: String { ext }
    var type: UTType { UTType(filenameExtension: ext) ?? .data }
}

enum Formats {
    static let image: [TargetFormat] = [
        .init(ext: "png", label: "PNG"),
        .init(ext: "jpg", label: "JPG"),
        .init(ext: "heic", label: "HEIC"),
        .init(ext: "tiff", label: "TIFF"),
        .init(ext: "gif", label: "GIF"),
        .init(ext: "bmp", label: "BMP"),
    ]

    static let video: [TargetFormat] = [
        .init(ext: "mp4", label: "MP4"),
        .init(ext: "mov", label: "MOV"),
        .init(ext: "gif", label: "GIF"),
    ]

    static let audio: [TargetFormat] = [
        .init(ext: "mp3", label: "MP3"),
        .init(ext: "wav", label: "WAV"),
        .init(ext: "m4a", label: "M4A"),
        .init(ext: "flac", label: "FLAC"),
    ]

    static let document: [TargetFormat] = [
        .init(ext: "pdf", label: "PDF"),
        .init(ext: "docx", label: "DOCX"),
        .init(ext: "rtf", label: "RTF"),
        .init(ext: "html", label: "HTML"),
        .init(ext: "txt", label: "TXT"),
        .init(ext: "odt", label: "ODT"),
    ]

    private static let extraDocumentTypes: Set<String> = [
        "org.openxmlformats.wordprocessingml.document",
        "com.microsoft.word.doc",
        "org.oasis-open.opendocument.text",
        UTType.rtfd.identifier,
    ]

    static func category(for type: UTType) -> FileCategory {
        if type.conforms(to: .image) { return .image }
        if type.conforms(to: .audiovisualContent) { return .media }
        if type.conforms(to: .pdf) { return .document }
        if type.conforms(to: .text) || extraDocumentTypes.contains(type.identifier) { return .document }
        return .unknown
    }

    /// Formats offered on the wheel for a given source file type.
    static func targets(for type: UTType) -> [TargetFormat] {
        let list: [TargetFormat]
        switch category(for: type) {
        case .image:    list = image
        case .media:    list = type.conforms(to: .movie) ? video + audio : audio
        case .document: list = document
        case .unknown:  list = []
        }
        return list.filter { $0.type != type }   // don't offer the format it already is
    }

    static func contentType(of url: URL) -> UTType? {
        (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
            ?? UTType(filenameExtension: url.pathExtension)
    }
}
