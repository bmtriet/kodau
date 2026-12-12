import AppKit
import AVFoundation
import Carbon
import KodauCore

/// The dashboard owns the mic. KodauIM remains a keyboard-only process.
@MainActor
final class VoiceDictation: NSObject, ObservableObject {
    private static let hotKeyID = EventHotKeyID(signature: 0x4B445643, id: 1)
    private weak var state: AppState?
    private var registration: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var job: Task<Void, Never>?
    private var gesture = DictationGesture()
    private var permissionID = UUID()
    private var nextSafetyCheck = 0.0
    @Published var mode = DictationMode(rawValue: UserDefaults.standard.string(forKey: "dictationGesture") ?? "") ?? .automatic {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "dictationGesture") }
    }
    private var originalFocus: AXUIElement?
    private var originalWindow: AXUIElement?
    private var pid: pid_t = 0
    private var requesting = false
    private var protectionTimer: Timer?
    @Published private(set) var testing = false
    @Published private(set) var testResult = ""
    private let hud = DictationHUD()
    let library = VoiceLibrary()
    private var edits: VoiceEditSession?

    private func stopEdits() {
        edits?.stop()
        edits = nil
    }
    private var recordingContext: (model: TranscriptionModel, key: String)?
    @Published private(set) var model = TranscriptionModel(rawValue: UserDefaults.standard.string(forKey: "voiceModel") ?? "") ?? .gemini

    func select(_ choice: TranscriptionModel) {
        guard model != choice else { return }
        cancel()
        model = choice
        UserDefaults.standard.set(choice.rawValue, forKey: "voiceModel")
    }

    @Published var enabled = UserDefaults.standard.object(forKey: "voiceEnabled") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "voiceEnabled")
            if !enabled { cancel() }
            refresh()
        }
    }
    @Published var autoPaste = UserDefaults.standard.object(forKey: "voicePaste") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoPaste, forKey: "voicePaste") }
    }
    @Published private(set) var conflict = false

    private var target: NSRunningApplication? {
        NSWorkspace.shared.frontmostApplication
    }

    func start(_ state: AppState) {
        self.state = state
        hud.cancelButton.target = self
        hud.cancelButton.action = #selector(cancel)
        var specs = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard status == noErr, key.signature == 0x4B445643, key.id == 1 else {
                return OSStatus(eventNotHandledErr)
            }
            let owner = Unmanaged<VoiceDictation>.fromOpaque(context).takeUnretainedValue()
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let time = GetEventTime(event)
            DispatchQueue.main.async { owner.handle(pressed: pressed, at: time) }
            return noErr
        }, 2, &specs, context, &handler)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refresh),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        refresh()
    }

    func stop() {
        cancel()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        handler = nil
        registration = nil
    }

    @objc func refresh() {
        if target?.processIdentifier != pid {
            stopEdits()
            originalFocus = nil
            if recorder != nil { cancel(); hud.show("Đã hủy ghi âm khi chuyển ứng dụng") }
        }
        guard enabled else {
            if let registration { UnregisterEventHotKey(registration); self.registration = nil }
            conflict = false
            return
        }
        guard registration == nil else { return }
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_D), UInt32(controlKey | optionKey),
            Self.hotKeyID, GetApplicationEventTarget(), 0, &registration)
        conflict = result != noErr || handler == nil
        if conflict { hud.show("Kodau không đăng ký được ⌃⌥D. Hãy kiểm tra phím tắt.") }
        UserDefaults.standard.set(!conflict, forKey: "voiceShortcutAvailable")
    }

    /// Temporary user-initiated diagnostic. Reads only secure-input state and AX roles.
    func testProtection() {
        if testing { cancel(); return }
        guard recorder == nil, job == nil, !requesting else { return }
        stopEdits()
        testing = true
        testResult = ""
        let deadline = Date().addingTimeInterval(90)
        hud.show("Thử bảo vệ ô nhập · Mic tắt", phase: .protection)
        protectionTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let state = self.state else { return }
                guard Date() < deadline else { self.cancel(); return }
                let check = SecureInputMonitor.isPasswordFieldOrSecureInputActive(
                    excludedBundleIDs: state.config.excludedBundleIDs)
                let value = check.isSecure ? "🔒 Chặn · " + (check.reason ?? "Ô bảo mật") : "Mic tắt · Chưa thấy cờ bảo mật"
                if self.testResult != value {
                    self.testResult = value
                    self.hud.update(value)
                }
            }
        }
    }

    private var safe: Bool {
        guard let state, let app = target, app.processIdentifier == pid else { return false }
        return !SecureInputMonitor.isPasswordFieldOrSecureInputActive(
            excludedBundleIDs: state.config.excludedBundleIDs).isSecure
    }

    private func focused(_ attribute: String) -> AXUIElement? {
        guard autoPaste, AXIsProcessTrusted() else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    func preview(reset: Bool = false) {
        guard !testing, !requesting, recorder == nil, job == nil else { return }
        if reset { hud.resetPosition() }
        hud.show("Kéo để đặt", phase: .preview)
    }

    private func handle(pressed: Bool, at time: TimeInterval) {
        guard enabled, !testing, job == nil else { return }
        let action = pressed ? gesture.press(at: time, mode: mode) : gesture.release(at: time)
        switch action {
        case .none: return
        case .finish:
            if recorder != nil { finish() } else { cancel() }
        case .begin:
            stopEdits()
            guard let app = target, let state else { cancel(); return }
            pid = app.processIdentifier
            guard safe else { cancel(); hud.show("Đang bảo vệ ô nhập hoặc ứng dụng ngoại lệ"); return }
            guard state.config.brainStrategy != .offlineOnly else { cancel(); hud.show("Chép lời cần kết nối mạng. Kodau đang ở chế độ offline."); return }
            let key = model.provider == .google ? state.config.effectiveAPIKey : (VoiceKeys.read(model.provider) ?? "")
            guard model.provider.accepts(key) else {
                cancel()
                hud.show("Kiểm tra khóa \(model.provider.rawValue) trong mục Giọng nói.")
                return
            }
            guard safe else { cancel(); return }
            recordingContext = (model, key)
            if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized {
                begin()
                return
            }
            requesting = true
            let id = UUID()
            permissionID = id
            Task {
                let allowed = await AVCaptureDevice.requestAccess(for: .audio)
                guard id == permissionID else { return }
                cancel()
                hud.show(allowed ? "Mic đã sẵn sàng. Nhấn ⌃⌥D để nói." : "Cho phép Kodau dùng mic trong Cài đặt hệ thống.")
            }
        }
    }

    private func begin() {
        originalWindow = focused(kAXFocusedWindowAttribute)
        originalFocus = focused(kAXFocusedUIElementAttribute)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        do {
            let r = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000.0, AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false
            ])
            recorder = r
            r.isMeteringEnabled = true
            guard r.record() else { throw CocoaError(.fileWriteUnknown) }
            nextSafetyCheck = 0
            hud.show(mode == .hold ? "Thả để dừng" : "Đang nghe", phase: .listening)
            let clock = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            timer = clock
            RunLoop.main.add(clock, forMode: .common)
        } catch {
            cancel()
            try? FileManager.default.removeItem(at: url)
            hud.show("Không mở được mic. Kiểm tra đầu vào âm thanh.")
        }
    }

    private func tick() {
        guard let recorder else { return }
        let now = GetCurrentEventTime()
        guard recorder.isRecording, state?.config.brainStrategy != .offlineOnly,
              now < nextSafetyCheck || safe else {
            cancel(); hud.show("Đã hủy ghi âm"); return
        }
        if now >= nextSafetyCheck { nextSafetyCheck = now + 0.2 }
        if recorder.currentTime >= 299 { finish(); return }
        recorder.updateMeters()
        hud.meter(seconds: recorder.currentTime, decibels: recorder.averagePower(forChannel: 0),
                  holding: gesture.endsOnRelease(at: now))
    }

    private func clearRecording() {
        recordingContext = nil
        gesture = DictationGesture()
        permissionID = UUID()
        requesting = false
        timer?.invalidate()
        timer = nil
        if let recorder {
            recorder.stop()
            try? FileManager.default.removeItem(at: recorder.url)
        }
        recorder = nil
    }

    @objc private func cancel() {
        stopEdits()
        protectionTimer?.invalidate()
        protectionTimer = nil
        testing = false
        clearRecording()
        job?.cancel()
        job = nil
        originalFocus = nil
        originalWindow = nil
        hud.hide()
    }

    private func finish() {
        guard let recorder, let recordingContext, let state, safe, state.config.brainStrategy != .offlineOnly else { cancel(); return }
        recorder.stop()
        let data = try? Data(contentsOf: recorder.url)
        clearRecording()
        guard let data else { hud.show("Không đọc được bản ghi."); return }
        hud.show("Đang chép lời…", phase: .processing)
        job = Task {
            do {
                let text = try await recordingContext.model.transcribe(audio: data, key: recordingContext.key)
                guard !Task.isCancelled else { return }
                deliver(text)
            } catch {
                guard !Task.isCancelled else { return }
                hud.show((error as? GeminiTranscription.Failure)?.errorDescription ?? "Không kết nối được với \(recordingContext.model.provider.rawValue).")
            }
            originalFocus = nil
            originalWindow = nil
            job = nil
        }
    }

    private func deliver(_ original: String) {
        if SecureInputMonitor.isPasswordFieldOrSecureInputActive(
            excludedBundleIDs: state?.config.excludedBundleIDs ?? []).isSecure {
            hud.show("Đã bỏ kết quả để bảo vệ ô nhập.")
            return
        }
        let result = library.enabled ? library.memory.applying(to: original) : (text: original, count: 0)
        let text = result.text
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(text, forType: .string) else { hud.show("Không sao chép được bản chép lời."); return }
        guard safe, autoPaste, let originalFocus, let originalWindow,
              let window = focused(kAXFocusedWindowAttribute), CFEqual(originalWindow, window),
              let focus = focused(kAXFocusedUIElementAttribute), CFEqual(originalFocus, focus),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { hud.show("Đã sao chép · Dán bằng ⌘V", phase: .success); return }
        let session = VoiceEditSession(field: focus, raw: original, pasted: text, library: library) { [weak self] in
            guard let self, self.safe, self.enabled, self.autoPaste,
                  let current = self.focused(kAXFocusedUIElementAttribute), CFEqual(focus, current),
                  let activeWindow = self.focused(kAXFocusedWindowAttribute), CFEqual(window, activeWindow)
            else { return false }
            return true
        }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.postToPid(pid)
        up.postToPid(pid)
        edits = session
        session?.start()
        hud.show(result.count > 0 ? "Đã sửa \(result.count) cụm · ⌘V" : "Đã chép lời · Dán lại bằng ⌘V", phase: .success)
    }
}
