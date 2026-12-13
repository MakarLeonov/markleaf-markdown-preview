import Foundation

enum InlineStyle {
    static func render(_ text: String, run: AttributedString.Runs.Run) -> String {
        let style = run.inlinePresentationIntent ?? []
        if style.contains(.lineBreak) { return "<br>" }
        if style.contains(.softBreak) { return "\n" }
        if style.contains(.blockHTML) { return "<pre>\(escapeHTML(text))</pre>" }
        if style.contains(.inlineHTML) { return escapeHTML(text) }

        var html: String
        if run.imageURL != nil {
            let caption = text.isEmpty ? "Изображение" : escapeHTML(text)
            html = "<span class=\"image\">\(caption)</span>"
        } else if style.contains(.code) {
            html = "<code>\(escapeHTML(text))</code>"
        } else {
            html = noteMarkup(text)
        }

        if style.contains(.stronglyEmphasized) { html = "<strong>\(html)</strong>" }
        if style.contains(.emphasized) { html = "<em>\(html)</em>" }
        if style.contains(.strikethrough) { html = "<del>\(html)</del>" }
        if let link = run.link {
            if let scheme = link.scheme?.lowercased(), ["http", "https"].contains(scheme), link.host != nil {
                return "<a rel=\"noreferrer noopener\" href=\"\(escapeHTML(link.absoluteString))\">\(html)</a>"
            }
            return "<span class=\"reference\">\(html)</span>"
        }
        return html
    }

    // Match before escaping, then escape every piece of user text exactly once.
    private static func noteMarkup(_ text: String) -> String {
        guard text.contains("[[") || text.contains("==") else { return escapeHTML(text) }
        let pattern = #/\[\[([^\[\]\n]+)\]\]|==([^=\n]+)==/#
        var html = ""
        var start = text.startIndex
        for match in text.matches(of: pattern) {
            html += escapeHTML(String(text[start..<match.range.lowerBound]))
            if let target = match.1 {
                let label = target.split(separator: "|", maxSplits: 1).last ?? target
                html += "<span class=\"reference\">\(escapeHTML(String(label)))</span>"
            } else if let highlighted = match.2 {
                html += "<mark>\(escapeHTML(String(highlighted)))</mark>"
            }
            start = match.range.upperBound
        }
        return html + escapeHTML(String(text[start...]))
    }
}
