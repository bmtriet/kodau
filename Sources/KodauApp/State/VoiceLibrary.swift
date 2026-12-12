import AppKit
import KodauCore
import UniformTypeIdentifiers

@MainActor
final class VoiceLibrary: ObservableObject {
    @Published private(set) var memory = VoiceMemory()
    @Published var error = ""
    @Published var status = ""
    @Published private(set) var canUndo = false
    @Published private(set) var backup: URL?
    @Published var enabled = UserDefaults.standard.object(forKey: "voiceRulesEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "voiceRulesEnabled") }
    }
    @Published var suggest = UserDefaults.standard.object(forKey: "voiceRulesSuggest") as? Bool ?? true {
        didSet { UserDefaults.standard.set(suggest, forKey: "voiceRulesSuggest") }
    }

    private let location = AppConfig.appSupportDirectory.appendingPathComponent("voice-memory.json")
    private let backupKey = "voiceBackupFile"
    private var previous: VoiceMemory?
    private var unreadable = false

    init() {
        backup = UserDefaults.standard.url(forKey: backupKey)
        guard FileManager.default.fileExists(atPath: location.path) else { return }
        do { memory = try VoiceMemory.read(location) }
        catch {
            unreadable = true
            self.error = "Không đọc được bộ nhớ. Tệp gốc được giữ nguyên. Nhập bản sao để khôi phục."
        }
    }

    private func updateBackup() {
        guard let backup else { return }
        do {
            try memory.write(backup)
        } catch {
            self.error = "Đã lưu trên máy. Không cập nhật được bản sao. Hãy chọn lại thư mục sao lưu."
        }
    }

    @discardableResult
    private func commit(_ updated: VoiceMemory, message: String, restore: Bool = false, undoing: Bool = false) -> Bool {
        do {
            guard updated != memory || unreadable else { status = "Không có thay đổi."; return true }
            if unreadable {
                guard restore else { throw VoiceMemory.Failure.badFile }
                try FileManager.default.copyItem(at: location, to: location.deletingLastPathComponent()
                    .appendingPathComponent("voice-memory-unreadable-\(UUID().uuidString).json"))
            }
            try updated.write(location)
            previous = (undoing || unreadable) ? nil : memory
            canUndo = previous != nil
            unreadable = false
            memory = updated
            error = ""
            status = message
            updateBackup()
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func save(_ rule: VoiceRule, replacing id: String? = nil) -> Bool {
        do {
            var updated = memory
            try updated.save(rule, replacing: id)
            return commit(updated, message: "Đã ghi nhớ cách viết mới.")
        } catch { self.error = error.localizedDescription; return false }
    }

    func remove(_ rule: VoiceRule) {
        var updated = memory
        updated.remove(rule.id)
        commit(updated, message: "Đã xóa cặp từ.")
    }

    func undo() {
        guard let previous else { return }
        commit(previous, message: "Đã hoàn tác.", undoing: true)
    }

    func exportFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Kodau-Voice-\(Date.now.formatted(.iso8601.year().month().day())).json"
        panel.message = "Bản sao dạng văn bản chỉ gồm các cặp từ. Hãy chọn nơi lưu riêng tư."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard url.standardizedFileURL != location.standardizedFileURL else { throw VoiceMemory.Failure.badFile }
            try memory.write(url)
            status = "Đã xuất \(memory.rules.count) cặp từ."
            error = ""
        } catch { self.error = error.localizedDescription }
    }

    func readImport() -> VoiceMemory? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.title = "Nhập bộ nhớ giọng nói"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            let data = try VoiceMemory.read(url)
            guard !data.rules.isEmpty else { self.error = "Tệp chưa có cặp từ nào."; return nil }
            error = ""
            return data
        } catch { self.error = error.localizedDescription; return nil }
    }

    func merge(_ other: VoiceMemory, replacing: Bool) {
        do {
            let updated = try memory.merging(other, replaceConflicts: replacing)
            commit(updated, message: "Đã nhập. Bộ nhớ có \(updated.rules.count) cặp từ.", restore: true)
        } catch { self.error = error.localizedDescription }
    }

    func selectBackupFolder() {
        guard !unreadable else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Sao lưu tại đây"
        panel.message = "Tự cập nhật tệp JSON mỗi khi bộ nhớ thay đổi. Tệp không mã hóa. Nếu chọn iCloud Drive, tệp sẽ theo tài khoản iCloud của bạn."
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let url = folder.appendingPathComponent("Kodau-Voice-\(UUID().uuidString.prefix(8)).json")
        do {
            try memory.write(url)
            backup = url
            UserDefaults.standard.set(url, forKey: backupKey)
            error = ""
            status = "Đã tạo bản sao. Trên máy mới hãy chọn Nhập và mở tệp này."
        } catch { self.error = error.localizedDescription }
    }

    func stopBackup() {
        UserDefaults.standard.removeObject(forKey: backupKey)
        backup = nil
        status = "Đã dừng sao lưu. Tệp cũ vẫn còn trong thư mục đã chọn."
        error = ""
    }
}
