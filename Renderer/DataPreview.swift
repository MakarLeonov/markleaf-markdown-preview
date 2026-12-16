import Foundation

enum DataPreview {
    // Keep the number of DOM nodes bounded even for very dense files.
    private static let maxLines = 12_000
    private static let maxTokens = 50_000

    static func json(_ source: String) -> String {
        do {
            _ = try JSONSerialization.jsonObject(with: Data(source.utf8), options: [.fragmentsAllowed])
        } catch {
            return plain(source, message: "Не удалось разобрать JSON. Показан исходный текст.")
        }

        // Format the original tokens. Re-serializing a dictionary would reorder keys,
        // collapse duplicate keys and potentially change numeric precision.
        let bytes = Array(source.utf8)
        var lines: [String] = []
        var line = ""
        var starts: [Int] = []
        var blocks: [(start: Int, end: Int, closing: UnicodeScalar)] = []
        var index = 0
        var tokens = 0
        var previous: UnicodeScalar?

        func newLine() {
            lines.append(line)
            line = String(repeating: "  ", count: starts.count)
        }

        while index < bytes.count {
            let symbol = UnicodeScalar(bytes[index])
            if symbol.properties.isWhitespace {
                index += 1
                continue
            }
            tokens += 1
            guard lines.count < maxLines, starts.count < 128, tokens <= maxTokens else {
                return unstyled(source)
            }
            let start = index
            index += 1
            let opened = previous == "{" || previous == "["
            let closing = symbol == "}" || symbol == "]"
            if opened && !closing { newLine() }
            switch symbol {
            case "{", "[":
                line.unicodeScalars.append(symbol)
                starts.append(lines.count)
            case "}", "]":
                guard let opening = starts.popLast(), previous != "," else {
                    return plain(source, message: "Не удалось разобрать JSON. Показан исходный текст.")
                }
                if !opened {
                    newLine()
                    blocks.append((opening, lines.count, symbol))
                }
                line.unicodeScalars.append(symbol)
            case ",":
                line += ","
                newLine()
            case ":":
                line += ": "
            case "\"":
                while index < bytes.count {
                    let current = UnicodeScalar(bytes[index])
                    index += 1
                    if current == "\"" { break }
                    if current == "\\", index < bytes.count { index += 1 }
                }
                let text = String(decoding: bytes[start..<index], as: UTF8.self)
                while index < bytes.count && UnicodeScalar(bytes[index]).properties.isWhitespace { index += 1 }
                let key = index < bytes.count && bytes[index] == UInt8(ascii: ":")
                line += token(text, key ? "key" : "string")
            default:
                while index < bytes.count {
                    let char = UnicodeScalar(bytes[index])
                    if char.properties.isWhitespace || char == "," || char == "]" || char == "}" { break }
                    index += 1
                }
                let value = String(decoding: bytes[start..<index], as: UTF8.self)
                let literal = value == "true" || value == "false" || value == "null"
                line += token(value, literal ? "keyword" : "number")
            }
            previous = symbol
        }
        lines.append(line)

        // Number the expanded document once so hiding descendants never renumbers siblings.
        var rows = lines.enumerated().map { index, text in
            "<span data-line=\"\(index + 1)\" class=\"line\">\(text)</span>"
        }
        for block in blocks {
            let comma = lines[block.end].hasSuffix(",") ? "," : ""
            let suffix = "…\(block.closing)\(comma)"
            rows[block.start] = "<details open><summary data-line=\"\(block.start + 1)\" data-folded=\"\(suffix)\" class=\"line\">"
                + "<span class=\"chevron\" aria-hidden=\"true\"></span>\(lines[block.start])</summary>"
            rows[block.end] += "</details>"
        }
        return "<div class=\"data json\">\(rows.joined())</div>"
    }

    static func yaml(_ source: String) -> String {
        let text = source.replacingOccurrences(of: "\r", with: "\n")
        var lines: [String] = []
        var blockIndent: Int?
        var tokens = 0

        // YAML is displayed as written. In particular, never expand aliases or execute tags.
        for line in text.split(separator: "\n", maxSplits: maxLines, omittingEmptySubsequences: false) {
            guard lines.count < maxLines else { return unstyled(source) }
            let indent = line.prefix(while: { $0 == " " }).count
            if let parent = blockIndent, indent > parent || line.isEmpty {
                lines.append(token(String(line), "string"))
                continue
            }
            blockIndent = nil
            var html = ""
            var rest = line[...]
            while let first = rest.first {
                tokens += 1
                guard tokens <= maxTokens else { return unstyled(source) }
                if first == "#" {
                    html += token(String(rest), "comment")
                    break
                }
                if first.isWhitespace || "[]{}:,".contains(first) || (first == "-" && rest.dropFirst().first?.isWhitespace == true) {
                    html.append(rest.removeFirst())
                    continue
                }

                let value: Substring
                if let quoted = rest.prefixMatch(of: #/"(?:[^"\\]|\\.)*"|'(?:[^']|'')*'/#) {
                    value = quoted.output
                } else {
                    // A colon or hash embedded in a URL is part of the scalar.
                    var end = rest.startIndex
                    while end < rest.endIndex {
                        let char = rest[end]
                        if "[]{},".contains(char) { break }
                        let next = rest.index(after: end)
                        if char == ":" && (next == rest.endIndex || rest[next].isWhitespace) { break }
                        if char == "#" && end > rest.startIndex && rest[rest.index(before: end)].isWhitespace { break }
                        end = next
                    }
                    value = rest[..<end]
                }
                rest = rest[value.endIndex...]
                let content = value.trimmingCharacters(in: .whitespaces)
                let key = rest.drop(while: \.isWhitespace).first == ":"
                let style: String
                if key {
                    style = "key"
                } else if content.wholeMatch(of: #/[|>][1-9+-]{0,2}/#) != nil {
                    blockIndent = indent
                    style = "keyword"
                } else if ["true", "false", "null", "~", "---", "..."].contains(content.lowercased()) {
                    style = "keyword"
                } else if Double(content) != nil {
                    style = "number"
                } else {
                    style = "string"
                }
                html += token(String(value), style)
            }
            lines.append(html)
        }
        if text.hasSuffix("\n") { lines.removeLast() }
        return numbered(lines)
    }

    private static func token(_ text: String, _ style: String) -> String {
        "<span class=\"\(style)\">\(escapeHTML(text))</span>"
    }

    private static func numbered(_ lines: [String]) -> String {
        let rows = lines.map { "<span class=\"line\">\($0)</span>" }.joined()
        return "<pre class=\"data\">\(rows)</pre>"
    }

    private static func unstyled(_ source: String) -> String {
        plain(source, message: "Для большого документа показан исходный текст без подсветки.")
    }

    private static func plain(_ source: String, message: String) -> String {
        "<p class=\"notice\">\(message)</p><pre class=\"data plain\">\(escapeHTML(source))</pre>"
    }
}
