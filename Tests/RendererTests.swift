import Foundation

@main
struct RendererTests {
    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    static func main() throws {
        var checks = 0
        func expect(_ ok: Bool, _ name: String) throws {
            guard ok else { throw Failure(description: "FAIL: \(name)") }
            checks += 1
        }
        func html(_ input: String) -> String {
            MarkdownDocument(source: input).html(css: "")
        }

        let mixed = html("# Заголовок **два**\r\n\r\n*три* и ~~четыре~~  \r\nпять")
        try expect(mixed.contains("<h1>Заголовок <strong>два</strong></h1>"), "heading and bold")
        try expect(mixed.contains("<em>три</em> и <del>четыре</del><br>пять"), "inline formatting")
        let list = html("3. Parent\n   - Child\n4. Second")
        try expect(list.contains("<ol start=\"3\"><li><p>Parent</p><ul>"), "offset list")
        try expect(list.contains("Child</p></li></ul></li><li><p>Second</p></li></ol>"), "nested list")
        let table = html("| a | b | c |\n|---|:-:|--:|\n| | **x** | |\n| y | z | 2 |")
        try expect(table.contains("<td></td><td class=\"center\"><strong>x</strong></td><td></td>"), "empty cells")
        try expect(table.contains("<td class=\"right\">2</td></tr></table>"), "right alignment")
        let properties = html("---\ntags: [alpha]\n---\n# Hello\n\n---")
        try expect(properties.contains("tags: [alpha]</pre><h1>Hello</h1><hr>"), "front matter and divider")
        let sample = try MarkdownDocument.read(URL(fileURLWithPath: "Samples/Маршрут.md"))
        let css = try String(contentsOfFile: "Extension/Reading.css", encoding: .utf8)
        let demo = sample.html(css: css)
        try expect(demo.contains("class=\"task done\"") && demo.contains("class=\"task\""), "tasks")
        try expect(demo.contains("<span class=\"reference\">папке с треками</span>"), "wiki alias")
        try expect(demo.contains("<mark>запасную батарею</mark>"), "highlight")
        try expect(demo.contains("<blockquote class=\"callout tip\">"), "callout")
        try expect(demo.contains("class=\"keyword\">let</span>"), "Swift highlighting")
        try expect(demo.contains("prefers-color-scheme: dark"), "bundled styles")

        let hostile = html("""
        <script>globalThis.bad = true</script>

        ![caption](https://example.org/track) [link](javascript:alert%281%29)
        [file](file:///etc/hosts) [ok](https://example.org/?a=1&b=2)

        [[alias|<b>]] ==<iframe>==

        ~~~a"><script>
        </code><img src=x> **raw** [[link]]
        ~~~
        """)
        try expect(!hostile.contains("<script") && !hostile.contains("<iframe") && !hostile.contains("<img"), "HTML escaping")
        try expect(!hostile.contains("href=\"file:") && !hostile.contains("href=\"javascript:"), "URL scheme restrictions")
        try expect(hostile.contains("href=\"https://example.org/?a=1&amp;b=2\""), "HTTPS link")
        try expect(!hostile.contains("/track") && hostile.contains("caption"), "image alt text only")
        try expect(hostile.contains("&lt;/code&gt;&lt;img src=x&gt; **raw** [[link]]"), "literal fenced code")
        try expect(html("   ").contains("Пустой документ"), "empty file")
        let fixture = URL(fileURLWithPath: "build/test-\(UUID().uuidString).md")
        defer { try? FileManager.default.removeItem(at: fixture) }
        try "# Привет".write(to: fixture, atomically: true, encoding: .utf16)
        try expect(try MarkdownDocument.read(fixture).html(css: "").contains("<h1>Привет</h1>"), "UTF-16")
        try Data([0xef, 0xbb, 0xbf] + Array("# Title".utf8)).write(to: fixture)
        try expect(try MarkdownDocument.read(fixture).html(css: "").contains("<h1>Title</h1>"), "UTF-8 BOM")
        try Data([0x00, 0xff]).write(to: fixture)
        try expect(try MarkdownDocument.read(fixture).html(css: "").contains("UTF-8"), "invalid input")
        try Data(repeating: 0x61, count: MarkdownDocument.byteLimit + 1).write(to: fixture)
        try expect(try MarkdownDocument.read(fixture).html(css: "").contains("больше 2 МБ"), "size limit")
        try demo.write(toFile: "build/Example.html", atomically: true, encoding: .utf8)
        print("Passed \(checks) checks. Sample: build/Example.html")
    }
}
