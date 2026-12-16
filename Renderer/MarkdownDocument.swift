import Foundation

enum MarkdownDocument {
    static func render(_ source: String) -> String {
        var text = source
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
            return metadata + rendered
        } else if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return metadata
        } else {
            return metadata + "<pre>\(escapeHTML(text))</pre>"
        }
    }
}
