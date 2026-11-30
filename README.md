# FormatWheel

Drag a file from Finder onto the wheel, release it on a format, and choose where to save.

## Setup (about 5 minutes)

1. Install FFmpeg for audio and video: `brew install ffmpeg`
2. In Xcode, choose File › New › Project › macOS › App. Set Interface to SwiftUI, Language to Swift, and name it **FormatWheel**.
3. Delete the generated `ContentView.swift` and `FormatWheelApp.swift`, then drag in all six `.swift` files from this folder.
4. Set the deployment target to macOS 13 or later.
5. Under Signing & Capabilities, remove **App Sandbox**. The sandbox blocks the app from running Homebrew's FFmpeg.
6. Press ⌘R.

## How it works

- **Hover:** When you drag a file over the window, the wheel fills with formats that fit that file. The slice under the cursor lights up.
- **Release on a slice:** The file is converted and a Save dialog opens, pointed at the original file's folder.
- **Release in the middle**, or if the wheel couldn't guess the type while hovering: the file loads, and you click a slice to convert. You can click more slices to make more versions.

## What converts to what

| Drop this | Wheel offers | Engine |
|---|---|---|
| Images (png, jpg, heic, tiff, gif, bmp, webp…) | PNG, JPG, HEIC, TIFF, GIF, BMP | ImageIO (built in) |
| Video (mp4, mov, mkv, avi, webm…) | MP4, MOV, GIF, MP3, WAV, M4A, FLAC | FFmpeg |
| Audio (mp3, wav, m4a, flac, aiff…) | MP3, WAV, M4A, FLAC | FFmpeg |
| Documents (txt, md, rtf, html, docx, doc, odt) | PDF, DOCX, RTF, HTML, TXT, ODT | NSAttributedString (built in) |
| PDF | DOCX, RTF, HTML, TXT, ODT | PDFKit + Vision OCR for scanned pages (built in) |

## Known limits

- An animated GIF dropped as an image keeps only its first frame.
- Transparent areas turn black when saving to JPG or BMP.
- Markdown is read as plain text, so headings and bold are not formatted.
- PDF to Word keeps text and basic formatting, but not tables, images, columns, headers or footers.
- Scanned PDF pages are read with OCR, so expect plain text and the occasional misread word.

## Shipping it to other people

To keep the sandbox (required for the Mac App Store), put a static `ffmpeg` binary in the app bundle under Copy Bundle Resources and code-sign it. The app checks the bundle first. Also turn on **User Selected File: Read/Write** in the sandbox settings.