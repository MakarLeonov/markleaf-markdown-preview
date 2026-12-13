import Foundation

/// Foundation gives each run a path from its innermost block up to the document.
/// Keep common ancestors open so mixed inline styles stay in one paragraph or cell.
struct BlockWriter {
    private typealias Block = PresentationIntent.IntentType
    private var stack: [Block] = []
    private var output = ""
    private var columns: [PresentationIntent.TableColumn] = []
    private var nextColumn = 0
    private var headerRow = false

    mutating func render(_ markdown: AttributedString) -> String {
        for run in markdown.runs {
            var text = String(markdown[run.range].characters)
            let path = Array((run.presentationIntent?.components ?? []).reversed())
            let shared = zip(stack, path).prefix { $0.identity == $1.identity }.count
            close(to: shared)
            for (index, block) in path.enumerated().dropFirst(shared) {
                let next = index + 1 < path.count ? path[index + 1].kind : nil
                open(block.kind, next: next, text: &text, plain: run.inlinePresentationIntent == nil)
                stack.append(block)
            }

            switch stack.last?.kind {
            case .thematicBreak:
                continue
            case .codeBlock(let language):
                output += CodeStyle.highlight(text, language: language)
            default:
                output += InlineStyle.render(text, run: run)
            }
        }
        close(to: 0)
        return output
    }

    private mutating func open(
        _ kind: PresentationIntent.Kind,
        next: PresentationIntent.Kind?,
        text: inout String,
        plain: Bool
    ) {
        switch kind {
        case .paragraph:
            output += "<p>"
        case .header(let level):
            output += "<h\(level)>"
        case .thematicBreak:
            output += "<hr>"
        case .orderedList:
            if case .listItem(let first) = next, first != 1 {
                output += "<ol start=\"\(first)\">"
            } else {
                output += "<ol>"
            }
        case .unorderedList:
            output += "<ul>"
        case .listItem:
            if plain, next == .paragraph, let match = text.prefixMatch(of: #/^\[([ xX])\](?:[ \t]+|$)/#) {
                let done = match.1 != " "
                text.removeSubrange(match.range)
                output += done ? "<li class=\"task done\">" : "<li class=\"task\">"
            } else {
                output += "<li>"
            }
        case .blockQuote:
            if plain, next == .paragraph, let match = text.prefixMatch(of: #/^\[!([A-Za-z]+)\][ \t]*/#) {
                let name = match.1.lowercased()
                text.removeSubrange(match.range)
                output += "<blockquote class=\"callout \(name)\"><strong class=\"label\">\(name)</strong>"
            } else {
                output += "<blockquote>"
            }
        case .codeBlock(let language):
            let hint = language?.prefix(while: { !$0.isWhitespace }) ?? ""
            let label = hint.isEmpty ? "" : "<div class=\"language\">\(escapeHTML(String(hint)))</div>"
            output += "<div class=\"source\">\(label)<pre><code>"
        case .table(let definitions):
            columns = definitions
            output += "<div class=\"scroll\"><table>"
        case .tableHeaderRow, .tableRow:
            headerRow = kind == .tableHeaderRow
            nextColumn = 0
            output += "<tr>"
        case .tableCell(let index):
            fillCells(until: index)
            let tag = headerRow ? "th" : "td"
            var alignment = ""
            if columns.indices.contains(index) {
                switch columns[index].alignment {
                case .right: alignment = " class=\"right\""
                case .center: alignment = " class=\"center\""
                default: break
                }
            }
            output += "<\(tag)\(alignment)>"
            nextColumn = index + 1
        @unknown default:
            break
        }
    }

    // Empty cells have no AttributedString runs. Restore them before the next cell or row end.
    private mutating func fillCells(until end: Int) {
        while nextColumn < end {
            output += headerRow ? "<th></th>" : "<td></td>"
            nextColumn += 1
        }
    }

    private mutating func close(to depth: Int) {
        while stack.count > depth {
            switch stack.removeLast().kind {
            case .paragraph: output += "</p>"
            case .header(let level): output += "</h\(level)>"
            case .orderedList: output += "</ol>"
            case .unorderedList: output += "</ul>"
            case .listItem: output += "</li>"
            case .blockQuote: output += "</blockquote>"
            case .codeBlock: output += "</code></pre></div>"
            case .table: output += "</table></div>"
            case .tableHeaderRow, .tableRow:
                fillCells(until: columns.count)
                output += "</tr>"
            case .tableCell:
                output += headerRow ? "</th>" : "</td>"
            case .thematicBreak: break
            @unknown default: break
            }
        }
    }
}
