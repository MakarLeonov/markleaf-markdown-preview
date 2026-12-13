import Foundation
import QuickLookUI
import UniformTypeIdentifiers

final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    func providePreview(
        for request: QLFilePreviewRequest,
        completionHandler handler: @escaping (QLPreviewReply?, Error?) -> Void
    ) {
        let url = request.fileURL
        let reply = QLPreviewReply(dataOfContentType: .html, contentSize: CGSize(width: 820, height: 780)) { _ in
            let bundle = Bundle(for: PreviewProvider.self)
            guard let styleURL = bundle.url(forResource: "Reading", withExtension: "css") else {
                throw CocoaError(.fileNoSuchFile)
            }
            let css = try String(contentsOf: styleURL, encoding: .utf8)
            let document = try MarkdownDocument.read(url)
            return Data(document.html(css: css).utf8)
        }
        handler(reply, nil)
    }
}
