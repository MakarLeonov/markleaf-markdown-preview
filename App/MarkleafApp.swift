import AppKit
import Foundation
import SwiftUI

@main
struct MarkleafApp: App {
    var body: some Scene {
        Window("Markleaf", id: "setup") {
            SetupView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}

private struct SetupView: View {
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 98, height: 98)
                .accessibilityHidden(true)
            Text("Markleaf")
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Text("Markdown в Quick Look")
                .font(.title3)
                .foregroundStyle(.secondary)
                .padding(.top, 3)
            HStack(spacing: 12) {
                Label("Маршрут.md", systemImage: "doc.text")
                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                Label("Пробел", systemImage: "space")
                    .padding(.horizontal, 13)
                    .padding(.vertical, 5)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
            }
            .font(.system(size: 14, weight: .medium))
            .padding(.vertical, 22)
            Text("Выберите файл в Finder и нажмите пробел.\nMarkleaf работает и после закрытия окна.")
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            Button("Показать пример в Finder", action: revealSample)
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.04, green: 0.45, blue: 0.33))
                .keyboardShortcut(.defaultAction)
                .padding(.top, 24)
            Button("Настройки расширений…", action: showSettings)
                .buttonStyle(.link)
                .padding(.top, 14)
                .help("Основные → Объекты входа и расширения → Быстрый просмотр → Markleaf")
        }
        .padding(.top, 20)
        .padding(.bottom, 32)
        .frame(width: 410)
        .alert("Markleaf", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // Reveal a disposable copy. The original in the signed app bundle stays read-only.
    private func revealSample() {
        do {
            guard let sample = Bundle.main.url(forResource: "Маршрут", withExtension: "md") else {
                throw CocoaError(.fileNoSuchFile)
            }
            let manager = Foundation.FileManager.default
            let folder = manager.temporaryDirectory.appendingPathComponent("Markleaf")
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent(sample.lastPathComponent)
            if !manager.fileExists(atPath: file.path) {
                try manager.copyItem(at: sample, to: file)
            }
            NSWorkspace.shared.activateFileViewerSelecting([file])
        } catch {
            errorMessage = "Не удалось показать пример. \(error.localizedDescription)"
        }
    }

    private func showSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension"),
              NSWorkspace.shared.open(url) else {
            errorMessage = "Откройте «Системные настройки» → «Основные» → «Объекты входа и расширения»."
            return
        }
    }
}
