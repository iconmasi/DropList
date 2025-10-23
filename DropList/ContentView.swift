import SwiftUI
import AppKit
internal import UniformTypeIdentifiers

struct ContentView: View {
    @State private var droppedFileNames: [String] = []
    @State private var copied = false

    var body: some View {
        VStack(spacing: 12) {
            Text("Dateien hierher ziehen")
                .font(.headline)

            dropZone
                .frame(width: 380, height: 160)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(style: StrokeStyle(lineWidth: 2, dash: [6,6]))
                )
                .cornerRadius(12)
                .padding(.bottom, 6)

            if !droppedFileNames.isEmpty {
                ScrollView {
                    Text(formattedList)
                        .font(.system(.body, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(8)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(8)
                }
                .frame(maxHeight: 160)

                HStack(spacing: 10) {
                    Button("Erneut kopieren") { copyToClipboard(formattedList) }
                    Button("Leeren") {
                        droppedFileNames.removeAll()
                        copied = false
                    }
                    Spacer()
                    if copied { Label("Kopiert ✓", systemImage: "checkmark.circle") }
                }
            }
        }
        .padding(16)
        .frame(minWidth: 420, minHeight: 300)
        .onAppear {
            // Optional: Fenster „always on top“
            if let win = NSApplication.shared.windows.first {
                win.level = .floating
                win.title = "DropToList"
            }
        }
    }

    private var dropZone: some View {
        ZStack {
            Text("… oder hier klicken, um Dateien zu wählen")
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            // Optional: Dateiauswahldialog
            let panel = NSOpenPanel()
            panel.allowsMultipleSelection = true
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            if panel.runModal() == .OK {
                handleURLs(panel.urls)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            // Drag&Drop-URLs einsammeln
            Task {
                let urls = await loadFileURLs(from: providers)
                handleURLs(urls)
            }
            return true
        }
    }

    private func handleURLs(_ urls: [URL]) {
        // Nur Dateinamen (ohne Pfad)
        let names = urls.map { $0.lastPathComponent }
        droppedFileNames = names
        let text = formattedList
        copyToClipboard(text)          // ⟵ automatisch kopieren
    }

    private var formattedList: String {
        droppedFileNames.map { "- \($0)" }.joined(separator: "\n")
    }

    private func copyToClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        copied = true
        // Kleines haptisches Feedback (optional, nur visuell)
        NSApp.requestUserAttention(.informationalRequest)
    }
}

// Util: File-Provider in URLs auflösen
private func loadFileURLs(from providers: [NSItemProvider]) async -> [URL] {
    await withTaskGroup(of: URL?.self) { group in
        for p in providers {
            group.addTask {
                await withCheckedContinuation { continuation in
                    _ = p.loadObject(ofClass: URL.self) { obj, _ in
                        continuation.resume(returning: obj)
                    }
                }
            }
        }

        var result: [URL] = []
        for await url in group {
            if let url {
                result.append(url)
            }
        }
        return result
    }
}
