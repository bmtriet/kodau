import SwiftUI
import KodauCore

struct VoiceMemoryLink: View {
    @ObservedObject var library: VoiceLibrary
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 13) {
                Image(systemName: "text.badge.checkmark").font(.system(size: 19)).foregroundStyle(Aura.ice)
                    .frame(width: 38, height: 38).background(Aura.ice.opacity(0.09), in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bộ nhớ giọng nói").font(Typography.section)
                    Text(library.error.isEmpty ? "Dạy cách viết tên riêng, thuật ngữ và chuyển bộ nhớ sang máy khác." : library.error)
                        .font(Typography.caption).foregroundStyle(library.error.isEmpty ? Aura.muted : .orange)
                }
                Spacer()
                Text(library.enabled ? "\(library.memory.rules.count) cặp từ" : "Tạm tắt")
                    .font(Typography.captionMedium).foregroundStyle(Aura.ice)
                Image(systemName: "chevron.right").foregroundStyle(Aura.dim)
            }.padding(15).contentShape(Rectangle()).auraPanel(16)
        }.buttonStyle(.plain)
    }
}

struct VoiceMemoryView: View {
    @ObservedObject var library: VoiceLibrary
    let back: () -> Void
    @State private var heard = ""
    @State private var written = ""
    @State private var editing: String?
    @State private var sample = ""
    @State private var search = ""
    @State private var incoming: VoiceMemory?
    @State private var replaceConflicts = false
    @State private var validation = ""
    @State private var limit = 40
    @FocusState private var focusHeard: Bool

    private var matches: [VoiceRule] {
        guard !search.isEmpty else { return library.memory.rules }
        return library.memory.rules.filter {
            $0.heard.localizedStandardContains(search) || $0.written.localizedStandardContains(search)
        }
    }

    var body: some View {
        PageScaffold("Bộ nhớ giọng nói", subtitle: "Áp dụng sau khi chép lời với mọi model, trước khi sao chép hoặc dán.") {
            HStack {
                Button(action: back) { Label("Giọng nói", systemImage: "chevron.left") }
                    .buttonStyle(.plain).foregroundStyle(Aura.ice)
                Spacer()
                Button("Nhập…") {
                    replaceConflicts = false
                    incoming = library.readImport()
                }.buttonStyle(AuraButton(primary: false, compact: true))
                Button("Xuất JSON…") { library.exportFile() }
                    .buttonStyle(AuraButton(primary: false, compact: true)).disabled(library.memory.rules.isEmpty)
                Toggle("Áp dụng", isOn: $library.enabled).toggleStyle(.switch)
            }.padding(.horizontal, Space.lg)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        editor.id("editor")
                        if !library.error.isEmpty || !library.status.isEmpty || library.canUndo {
                            HStack {
                                Text(library.error.isEmpty ? library.status : library.error)
                                    .foregroundStyle(library.error.isEmpty ? Aura.mint : .orange)
                                Spacer()
                                if library.canUndo {
                                    Button("Hoàn tác") { library.undo(); resetEditor() }
                                        .buttonStyle(.plain).foregroundStyle(Aura.ice)
                                }
                            }.font(Typography.captionMedium)
                        }
                        rules(proxy)
                        backup
                    }.padding(.horizontal, Space.lg).padding(.bottom, 30)
                }
            }
        }
        .sheet(isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } })) {
            if let incoming {
                importPreview(incoming)
            }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label(editing == nil ? "Thêm cách viết" : "Sửa cách viết", systemImage: "waveform").font(Typography.section)
                Spacer()
                if editing != nil { Button("Hủy") { resetEditor() }.buttonStyle(.plain) }
            }
            HStack(spacing: 10) {
                TextField("Nghe thành · clip bò", text: $heard).focused($focusHeard)
                    .accessibilityLabel("Cụm từ nghe nhầm")
                Image(systemName: "arrow.right").foregroundStyle(Aura.iris)
                TextField("Viết đúng · ClipBo", text: $written).accessibilityLabel("Cách viết đúng")
                    .onSubmit(save)
                Button(editing == nil ? "Ghi nhớ" : "Lưu", action: save).buttonStyle(AuraButton(compact: true))
                    .disabled(heard.isEmpty || written.isEmpty)
            }.textFieldStyle(.roundedBorder).controlSize(.large)
            if !validation.isEmpty { Text(validation).foregroundStyle(.orange).font(Typography.caption) }
            Text("Khớp cả cụm, không phân biệt hoa thường nhưng giữ dấu tiếng Việt. Với từ dễ nhầm, hãy thêm cả cụm ngữ cảnh.")
                .foregroundStyle(Aura.muted).font(Typography.caption).fixedSize(horizontal: false, vertical: true)
            Divider()
            Toggle("Hỏi khi nhận ra từ vừa sửa sau khi tự dán", isOn: $library.suggest)
                .toggleStyle(.switch).disabled(!library.enabled)
            Text("Trong tối đa 60 giây, Kodau so sánh vùng vừa dán trong cùng ô nhập được hỗ trợ. Chỉ ghi nhớ khi bạn đồng ý. Nếu không thấy gợi ý, thêm cặp từ ở trên.")
                .font(Typography.caption).foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
        }.padding(17).auraPanel(18, highlight: true)
    }

    private func resetEditor() {
        editing = nil
        heard = ""
        written = ""
        validation = ""
    }

    private func save() {
        let rule = VoiceRule(heard, written)
        guard library.save(rule, replacing: editing) else { validation = library.error; return }
        resetEditor()
    }

    private func rules(_ proxy: ScrollViewProxy) -> some View {
        let filtered = matches
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Đã nhớ · \(library.memory.rules.count)").font(Typography.section)
                Spacer()
                TextField("Tìm cặp từ", text: $search).textFieldStyle(.roundedBorder).frame(maxWidth: 200)
                    .onChange(of: search) { _,_ in limit = 40 }
            }
            if filtered.isEmpty {
                Text(search.isEmpty ? "Chưa có cặp từ. Ví dụ, bạn có thể dạy Kodau viết “SmartShot” khi nghe “smart shot”." : "Không tìm thấy cặp từ.")
                    .font(Typography.caption).foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(filtered.prefix(limit)) { rule in
                Divider()
                HStack(spacing: 12) {
                    Text(rule.heard).foregroundStyle(Aura.muted).frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "arrow.right").foregroundStyle(Aura.dim)
                    Text(rule.written).foregroundStyle(Aura.ice).frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        editing = rule.id
                        heard = rule.heard
                        written = rule.written
                        validation = ""
                        proxy.scrollTo("editor", anchor: .top)
                        focusHeard = true
                    } label: { Image(systemName: "pencil") }.buttonStyle(.plain).help("Sửa cặp từ")
                    Button {
                        if rule.id == editing { resetEditor() }
                        library.remove(rule)
                        proxy.scrollTo("editor", anchor: .top)
                    } label: { Image(systemName: "trash") }.buttonStyle(.plain).help("Xóa cặp từ")
                }.font(.system(size: 14, weight: .medium))
            }
            if filtered.count > limit { Button("Xem thêm") { limit += 40 } }
            if !library.memory.rules.isEmpty {
                Divider()
                TextField("Thử một câu trên máy, không bật mic", text: $sample).textFieldStyle(.roundedBorder)
                if !sample.isEmpty {
                    Text(library.memory.applying(to: sample).text).foregroundStyle(Aura.mint)
                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
            }
        }.padding(17).auraPanel(18)
    }

    private var backup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Sao lưu và chuyển máy", systemImage: "externaldrive").font(Typography.section)
            Text("Tệp JSON chỉ gồm các cặp từ, không mã hóa. Chọn một thư mục riêng hoặc iCloud Drive để tự cập nhật bản sao. Trên Mac mới, bấm Nhập và chọn tệp đó.")
                .font(Typography.caption).foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
            HStack {
                if let url = library.backup {
                    Button { NSWorkspace.shared.activateFileViewerSelecting([url]) } label: {
                        Label(url.lastPathComponent, systemImage: "folder").lineLimit(1)
                    }.help(url.path).buttonStyle(.plain).foregroundStyle(Aura.ice)
                    Spacer()
                    Button("Dừng sao lưu") { library.stopBackup() }.buttonStyle(.plain)
                }
                Button(library.backup == nil ? "Chọn thư mục sao lưu…" : "Đổi thư mục…") {
                    library.selectBackupFolder()
                }.buttonStyle(AuraButton(primary: false, compact: true))
            }
            Text("Đây là bản sao một chiều. Tệp không chứa âm thanh, lịch sử chép lời, từ điển gõ phím hoặc khóa API.")
                .font(Typography.caption).foregroundStyle(Aura.dim).fixedSize(horizontal: false, vertical: true)
        }.padding(17).auraPanel(18)
    }

    private func importPreview(_ file: VoiceMemory) -> some View {
        let counts = library.memory.preview(file)
        return VStack(alignment: .leading, spacing: 15) {
            Text("Nhập bộ nhớ giọng nói").font(Typography.section)
            Text("\(counts.new) cặp mới  ·  \(counts.conflicts) khác cách viết  ·  \(file.rules.count - counts.new - counts.conflicts) đã có")
                .foregroundStyle(Aura.muted)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(file.rules) { rule in
                        HStack { Text(rule.heard); Image(systemName: "arrow.right"); Text(rule.written).foregroundStyle(Aura.ice) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 165)
            if counts.conflicts > 0 {
                Toggle("Dùng cách viết từ tệp cho các cặp xung đột", isOn: $replaceConflicts)
                    .toggleStyle(.switch)
                Text("Nếu tắt, Kodau giữ cách viết trên máy này.").foregroundStyle(Aura.muted)
            }
            HStack {
                Spacer()
                Button("Hủy") { incoming = nil }.keyboardShortcut(.cancelAction)
                Button("Nhập") { library.merge(file, replacing: replaceConflicts); incoming = nil; resetEditor() }
                    .buttonStyle(AuraButton(compact: true))
            }
        }.padding(24).frame(width: 495).auraSheet()
    }
}
