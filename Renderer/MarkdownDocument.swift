import Foundation

struct MarkdownDocument {
    // Bound the work done in the system preview process, even if the file grows while reading.
    static let byteLimit = 2 * 1024 * 1024
    private let body: String

    static func read(_ url: URL) throws -> MarkdownDocument {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: byteLimit + 1) ?? Data()
        guard data.count <= byteLimit else {
            return MarkdownDocument(message: "Файл больше 2 МБ. Откройте его в редакторе.")
        }
        let encoding: String.Encoding
        if data.starts(with: [0xff, 0xfe]) || data.starts(with: [0xfe, 0xff]) {
            encoding = .utf16
        } else {
            encoding = .utf8
        }
        guard let source = String(data: data, encoding: encoding), !source.utf8.contains(0) else {
            return MarkdownDocument(message: "Для предпросмотра сохраните текст в UTF-8 или UTF-16 с BOM.")
        }
        return MarkdownDocument(source: source)
    }

    private init(message: String) {
        body = "<p class=\"notice\">\(escapeHTML(message))</p>"
    }

    init(source: String) {
        var text = source.replacingOccurrences(of: "\r\n", with: "\n")
        if text.first == "\u{feff}" { text.removeFirst() }

        var metadata = ""
        if text.hasPrefix("---\n"), let end = text.dropFirst(4).range(of: "\n---\n") {
            let start = text.index(text.startIndex, offsetBy: 4)
            let content = text[start..<end.lowerBound]
            if content.contains(":") {
                metadata = "<pre class=\"properties\">\(escapeHTML(String(content)))</pre>"
                text = String(text[end.upperBound...])
            }
        }

        let rendered: String
        do {
            let markdown = try AttributedString(markdown: text)
            var writer = BlockWriter()
            rendered = writer.render(markdown)
        } catch {
            rendered = ""
        }

        if !rendered.isEmpty {
            body = metadata + rendered
        } else if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body = metadata.isEmpty ? "<p class=\"notice\">Пустой документ</p>" : metadata
        } else {
            body = metadata + "<pre>\(escapeHTML(text))</pre>"
        }
    }

    func html(css: String) -> String {
        """
        <!doctype html>
        <html><head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
        <meta name="color-scheme" content="light dark">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>\(css)</style>
        </head><body><main>\(body)</main></body></html>
        """
    }
}

func escapeHTML(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
        .replacingOccurrences(of: "'", with: "&#39;")
}
