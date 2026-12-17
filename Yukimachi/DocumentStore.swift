import Foundation
import AppKit
import UniformTypeIdentifiers

/// 書いた文章を持っておく場所。
/// - 自動保存: ~/Library/Application Support/Yukimachi/note.txt（いつも裏で保存）
/// - ⌘S: 好きな場所にテキストファイルとして保存（1回目は場所を選ぶ、2回目からは同じファイルに上書き）
final class DocumentStore: ObservableObject {
    @Published var text: String {
        didSet { scheduleAutosave() }
    }
    /// ⌘S で保存したファイルの場所
    @Published private(set) var savedURL: URL? {
        didSet { UserDefaults.standard.set(savedURL?.path, forKey: "savedFilePath") }
    }
    /// 画面に少しだけ出すお知らせ（「保存しました」など）
    @Published private(set) var toast: String?

    private let autosaveURL: URL
    private var pendingAutosave: DispatchWorkItem?
    private var hideToast: DispatchWorkItem?

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Yukimachi", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        autosaveURL = dir.appendingPathComponent("note.txt")
        text = (try? String(contentsOf: autosaveURL, encoding: .utf8)) ?? ""
        if let path = UserDefaults.standard.string(forKey: "savedFilePath") {
            savedURL = URL(fileURLWithPath: path)
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.autosaveNow() }
    }

    // MARK: - ⌘S の保存

    func save() {
        if let url = savedURL, FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path) {
            write(to: url)
        } else {
            saveAs()
        }
    }

    func saveAs() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = savedURL?.lastPathComponent ?? suggestedFileName()
        if let dir = savedURL?.deletingLastPathComponent() {
            panel.directoryURL = dir
        }

        let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            self.savedURL = url
            self.write(to: url)
        }
        if let window = NSApp.keyWindow ?? NSApp.windows.first {
            panel.beginSheetModal(for: window, completionHandler: finish)
        } else {
            finish(panel.runModal())
        }
    }

    private func write(to url: URL) {
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            showToast("「\(url.lastPathComponent)」に保存しました")
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "保存できませんでした"
            alert.runModal()
        }
    }

    /// 最初の行をファイル名の候補にする
    private func suggestedFileName() -> String {
        let firstLine = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        let cleaned = String(firstLine.prefix(24))
            .replacingOccurrences(of: "/", with: "／")
            .replacingOccurrences(of: ":", with: "：")
        return (cleaned.isEmpty ? "無題" : cleaned) + ".txt"
    }

    private func showToast(_ message: String) {
        toast = message
        hideToast?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.toast = nil }
        hideToast = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    // MARK: - 自動保存（裏で常に）

    private func scheduleAutosave() {
        pendingAutosave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.autosaveNow() }
        pendingAutosave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    func autosaveNow() {
        // 中身のあるファイルを空で上書きするときは、念のため控えを残しておく
        if text.isEmpty,
           let old = try? String(contentsOf: autosaveURL, encoding: .utf8), !old.isEmpty {
            let backup = autosaveURL.deletingLastPathComponent().appendingPathComponent("note-backup.txt")
            try? old.write(to: backup, atomically: true, encoding: .utf8)
        }
        try? text.write(to: autosaveURL, atomically: true, encoding: .utf8)
    }
}
