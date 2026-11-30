import AppKit
import ImageIO
import UniformTypeIdentifiers

enum ConversionError: LocalizedError {
    case unsupported
    case unreadable
    case writeFailed
    case ffmpegMissing
    case ffmpegFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupported:          return "This conversion isn't supported."
        case .unreadable:           return "The file couldn't be read."
        case .writeFailed:          return "The converted file couldn't be written."
        case .ffmpegMissing:        return "FFmpeg is missing. Install it with: brew install ffmpeg"
        case .ffmpegFailed(let m):  return "FFmpeg stopped: \(m)"
        }
    }
}

enum Converter {
    static func convert(_ input: URL, to format: TargetFormat, output: URL) async throws {
        let scoped = input.startAccessingSecurityScopedResource()
        defer { if scoped { input.stopAccessingSecurityScopedResource() } }

        guard let type = Formats.contentType(of: input) else { throw ConversionError.unsupported }
        switch Formats.category(for: type) {
        case .image:    try convertImage(input, to: format, output: output)
        case .document: try await convertDocument(input, to: format, output: output)
        case .media:    try await convertMedia(input, to: format, output: output)
        case .unknown:  throw ConversionError.unsupported
        }
    }

    // MARK: Images — native ImageIO, no dependencies

    private static func convertImage(_ input: URL, to format: TargetFormat, output: URL) throws {
        guard let source = CGImageSourceCreateWithURL(input as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ConversionError.unreadable
        }
        guard let dest = CGImageDestinationCreateWithURL(
            output as CFURL, format.type.identifier as CFString, 1, nil) else {
            throw ConversionError.unsupported
        }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.9]
        CGImageDestinationAddImage(dest, image, options as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw ConversionError.writeFailed }
    }

    // MARK: Documents — native NSAttributedString (txt, rtf, html, docx, doc, odt in; + pdf out)

    @MainActor
    private static func convertDocument(_ input: URL, to format: TargetFormat, output: URL) throws {
        let text = try NSAttributedString(url: input, options: [:], documentAttributes: nil)

        if format.ext == "pdf" {
            try writePDF(text, to: output)
            return
        }

        let docType: NSAttributedString.DocumentType
        switch format.ext {
        case "txt":  docType = .plain
        case "rtf":  docType = .rtf
        case "docx": docType = .officeOpenXML
        case "html": docType = .html
        case "odt":  docType = .openDocument
        default:     throw ConversionError.unsupported
        }

        var attributes: [NSAttributedString.DocumentAttributeKey: Any] = [.documentType: docType]
        if docType == .plain {
            attributes[.characterEncoding] = String.Encoding.utf8.rawValue
        }
        let data = try text.data(from: NSRange(location: 0, length: text.length),
                                 documentAttributes: attributes)
        try data.write(to: output)
    }

    @MainActor
    private static func writePDF(_ text: NSAttributedString, to output: URL) throws {
        let info = NSPrintInfo(dictionary: [.jobSavingURL: output])
        info.jobDisposition = .save
        info.paperSize = NSSize(width: 612, height: 792)   // US Letter
        info.topMargin = 54
        info.bottomMargin = 54
        info.leftMargin = 54
        info.rightMargin = 54
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic

        let width = info.paperSize.width - info.leftMargin - info.rightMargin
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 1))
        view.appearance = NSAppearance(named: .aqua)        // black text even in dark mode
        view.isVerticallyResizable = true
        view.textContainer?.widthTracksTextView = true
        view.textStorage?.setAttributedString(text)
        view.sizeToFit()

        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        guard operation.run() else { throw ConversionError.writeFailed }
    }

    // MARK: Audio & video — FFmpeg

    private static func convertMedia(_ input: URL, to format: TargetFormat, output: URL) async throws {
        guard let ffmpeg = findFFmpeg() else { throw ConversionError.ffmpegMissing }

        var args = ["-hide_banner", "-loglevel", "error", "-nostdin", "-y", "-i", input.path]
        if format.type.conforms(to: .audio) { args.append("-vn") }               // drop video track
        if format.ext == "gif" { args += ["-vf", "fps=12,scale=480:-1:flags=lanczos"] }
        args.append(output.path)

        let process = Process()
        process.executableURL = ffmpeg
        process.arguments = args
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            process.terminationHandler = { p in
                if p.terminationStatus == 0 {
                    cont.resume()
                } else {
                    let data = errors.fileHandleForReading.readDataToEndOfFile()
                    let message = String(decoding: data, as: UTF8.self)
                        .split(separator: "\n").last.map(String.init)
                        ?? "exit code \(p.terminationStatus)"
                    cont.resume(throwing: ConversionError.ffmpegFailed(message))
                }
            }
            do { try process.run() } catch { cont.resume(throwing: error) }
        }
    }

    private static func findFFmpeg() -> URL? {
        if let bundled = Bundle.main.url(forResource: "ffmpeg", withExtension: nil) {
            return bundled
        }
        return ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }
}
