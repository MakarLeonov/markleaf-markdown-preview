import Foundation

/// Small lexical highlighter for common fenced examples. Unknown languages stay verbatim.
enum CodeStyle {
    private static let keywords: Set<Substring> = [
        "actor", "as", "async", "await", "break", "case", "catch", "class", "const", "continue",
        "def", "default", "defer", "do", "else", "enum", "export", "extends", "false", "False",
        "for", "from", "func", "function", "guard", "if", "import", "in", "init", "interface",
        "is", "let", "new", "nil", "None", "null", "private", "public", "return", "static",
        "struct", "switch", "throw", "throws", "true", "True", "try", "type", "var", "while", "yield"
    ]

    static func highlight(_ code: String, language: String?) -> String {
        let lang = language?.lowercased().split(whereSeparator: \.isWhitespace).first
        let hashComments = lang == "py" || lang == "python"
        let supported = ["swift", "js", "javascript", "ts", "typescript", "json"]
        guard code.utf8.count < 32_768, hashComments || supported.contains(String(lang ?? "")) else {
            return escapeHTML(code)
        }

        let pattern = #/\/\/[^\n]*|#[^\n]*|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|\b[0-9]+(?:\.[0-9]+)?\b|\b[A-Za-z_][A-Za-z_0-9]*\b/#
        var result = ""
        var cursor = code.startIndex
        for token in code.matches(of: pattern) {
            let value = token.output
            let style: String
            switch value.first {
            case "#" where hashComments, "/" where !hashComments: style = "comment"
            case "\"", "'": style = "string"
            case let digit? where digit.isNumber: style = "number"
            default:
                guard keywords.contains(value) else { continue }
                style = "keyword"
            }
            result += escapeHTML(String(code[cursor..<token.range.lowerBound]))
            result += "<span class=\"\(style)\">\(escapeHTML(String(value)))</span>"
            cursor = token.range.upperBound
        }
        return result + escapeHTML(String(code[cursor...]))
    }
}
