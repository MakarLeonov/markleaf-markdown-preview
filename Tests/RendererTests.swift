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
            PreviewDocument(source: input).html(css: "")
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
        let sample = try PreviewDocument.read(URL(fileURLWithPath: "Samples/Маршрут.md"))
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
        func preview(_ source: String, ext: String) -> String {
            PreviewDocument(source: source, fileExtension: ext).html(css: "")
        }
        func rows(_ page: String) -> [String] {
            let marked = page.replacingOccurrences(of: #"<(?:summary|span) [^>]*class="line">"#,
                                                   with: "<row>", options: .regularExpression)
            return marked.components(separatedBy: "<row>").dropFirst().map {
                $0.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .replacingOccurrences(of: "&quot;", with: "\"")
                    .replacingOccurrences(of: "&#39;", with: "'")
                    .replacingOccurrences(of: "&lt;", with: "<")
                    .replacingOccurrences(of: "&gt;", with: ">")
                    .replacingOccurrences(of: "&amp;", with: "&")
            }
        }

        let json = try PreviewDocument.read(URL(fileURLWithPath: "Samples/Маршрут.json")).html(css: css)
        try expect(json.contains("class=\"key\">&quot;name&quot;") && rows(json).count > 10, "minified JSON file")
        let compact = #"{ "z": [true,null,{},[]], "a" : -4.20e-05,"a":9007199254740993 }"#
        let pretty = preview(compact, ext: "JSON")
        try expect(rows(pretty) == [
            "{", "  \"z\": [", "    true,", "    null,", "    {},", "    []", "  ],",
            "  \"a\": -4.20e-05,", "  \"a\": 9007199254740993", "}"
        ], "JSON indentation, original order, duplicate keys and exact numbers")
        let tree = DataPreview.json(#"{"a":[{"b":1},{"c":[]}],"d":{},"e":"[}]"}"#)
        try expect(tree.components(separatedBy: "<details open>").count == 5
            && tree.components(separatedBy: "</details>").count == 5, "all nonempty containers open by default")
        try expect(tree.hasPrefix(#"<div class="data json"><details open><summary data-line="1" data-folded="…}""#)
            && tree.hasSuffix("}</span></details></div>"), "foldable root object")
        try expect(tree.contains(#"<summary data-line="2" data-folded="…],""#)
            && tree.contains(#"<summary data-line="3" data-folded="…},""#)
            && tree.contains(#"<summary data-line="6" data-folded="…}""#), "collapsed closing brackets and commas")
        try expect(tree.contains(#"},</span></details><details open><summary data-line="6""#)
            && tree.contains(#"],</span></details><span data-line="10""#), "siblings stay outside the folded subtree")
        try expect(DataPreview.json("[1]").contains(#"<summary data-line="1" data-folded="…]""#)
            && !DataPreview.json("[]").contains("<details") && !DataPreview.json("{}").contains("<details")
            && !DataPreview.json("42").contains("<details"), "root array, empty containers and scalar")
        let fake = DataPreview.json(#"["</summary></details><script>"]"#)
        try expect(fake.contains("&lt;/summary&gt;&lt;/details&gt;&lt;script&gt;")
            && !fake.contains("<script"), "JSON text cannot inject disclosure markup")
        let escaped = #""Привет \" , : } [ \\ \u2600 </span><script>""#
        let string = preview(escaped, ext: "json")
        try expect(rows(string) == [escaped] && !string.contains("<script>"), "escaped JSON string")
        try expect(rows(preview("false", ext: "json")) == ["false"], "top-level JSON literal")
        let broken = preview("{\"tag\": <img>}", ext: "json")
        try expect(broken.contains("Не удалось разобрать JSON") && broken.contains("&lt;img&gt;")
            && !broken.contains("<details"), "broken JSON fallback")
        try expect(preview("[1,]", ext: "json").contains("[1,]"), "trailing comma fallback")
        let yamlFile = URL(fileURLWithPath: "Samples/Маршрут.yaml")
        let yaml = try PreviewDocument.read(yamlFile).html(css: css)
        let original = try String(contentsOf: yamlFile, encoding: .utf8)
        try expect(rows(yaml).joined(separator: "\n") + "\n" == original, "YAML indentation, spacing and comments")
        try expect(yaml.contains("class=\"key\">minutes") && yaml.contains("class=\"number\">100"), "YAML scalar colors")
        let multi = """
        ---
        links:
          - "https://example.org/#hash" # note
          - https://example.org/x#y
        'quoted key': false
        note: |-
          # plain text
          <script>hello</script>
        ---
        flags: [true, null, 3]
        """
        let yml = preview("\u{feff}" + multi.replacingOccurrences(of: "\n", with: "\r\n"), ext: "YML")
        try expect(rows(yml).joined(separator: "\n") == multi, "YML alias, BOM, CRLF and multiple documents")
        try expect(yml.contains("class=\"comment\"># note") && !yml.contains("class=\"comment\"># plain"), "YAML block scalar")
        try expect(!yml.contains("<script>") && !yml.contains("<a ") && !yml.contains("<h1>"), "inert YAML content")
        try expect(preview("\n", ext: "yaml").contains("Пустой документ"), "empty YAML")
        let large = String(repeating: "a: 1\n", count: 12_001)
        try expect(preview(large, ext: "yaml").contains("без подсветки"), "bounded YAML output")
        let deep = String(repeating: "[", count: 150) + String(repeating: "]", count: 150)
        try expect(preview(deep, ext: "json").contains(deep), "bounded JSON depth")

        let fixture = URL(fileURLWithPath: "build/test-\(UUID().uuidString).md")
        defer { try? FileManager.default.removeItem(at: fixture) }
        try "# Привет".write(to: fixture, atomically: true, encoding: .utf16)
        try expect(try PreviewDocument.read(fixture).html(css: "").contains("<h1>Привет</h1>"), "UTF-16")
        try Data([0xef, 0xbb, 0xbf] + Array("# Title".utf8)).write(to: fixture)
        try expect(try PreviewDocument.read(fixture).html(css: "").contains("<h1>Title</h1>"), "UTF-8 BOM")
        try Data([0x00, 0xff]).write(to: fixture)
        try expect(try PreviewDocument.read(fixture).html(css: "").contains("UTF-8"), "invalid input")
        try Data(repeating: 0x61, count: PreviewDocument.byteLimit + 1).write(to: fixture)
        try expect(try PreviewDocument.read(fixture).html(css: "").contains("больше 2 МБ"), "size limit")
        try demo.write(toFile: "build/Example.html", atomically: true, encoding: .utf8)
        print("Passed \(checks) checks. Sample: build/Example.html")
    }
}
