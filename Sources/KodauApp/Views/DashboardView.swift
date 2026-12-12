import SwiftUI
import KodauCore

public struct DashboardView: View {
    @EnvironmentObject private var appState: AppState
    @State private var expanded = true
    @State private var hover: DashboardTab?
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init() {}

    public var body: some View {
        HStack(spacing: 0) {
            sidebar
            VStack(spacing: 0) {
                if let attention = attentionCallout {
                    CalloutBanner(icon: attention.icon, title: attention.title, message: attention.message,
                                  actionTitle: attention.actionTitle, action: attention.action)
                        .padding(.horizontal, Space.lg).padding(.top, 6)
                    danglingInputSourceError
                }
                detailTabContent
                    .frame(maxWidth: 1200, maxHeight: .infinity)
                    .frame(maxWidth: .infinity)
            }
            .padding(.bottom, 4)
        }
        .background(AuraBackdrop())
        .preferredColorScheme(.dark)
        .tint(Color(hex: 0x8681FC))
        .frame(minWidth: 898, minHeight: 560)
        .sheet(isPresented: $appState.showAPIKeyDialog) {
            APIKeyDialogView().environmentObject(appState).auraSheet()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                if expanded {
                    AuraArtwork(orbOnly: true, animated: false).frame(width: 42,height: 42)
                    Button { appState.selectedTab = .dictionary } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Kodau").font(.system(size: 22, weight: .bold, design: .rounded)).tracking(-0.55)
                            let full = appState.store.freeLimitReached
                            Text(appState.store.isPremium ? "Premium" : full ? "Free · Đã đầy" :
                                "Free · \(appState.stats.uniqueWordsLearned)/\(PremiumLicense.freeLimit)")
                                .font(.system(size: 11, weight: .semibold)).foregroundStyle(full ? Color.orange : Aura.ice)
                        }
                    }.buttonStyle(.plain).help("Xem giới hạn học từ và kích hoạt Premium")
                    Spacer()
                }
                Button { withAnimation(reduce ? nil : .easeInOut(duration: 0.18)) { expanded.toggle() } } label: {
                    Image(systemName: "sidebar.left").font(.system(size: 15)).foregroundStyle(Aura.muted)
                        .frame(width: 30,height: 32).contentShape(Rectangle())
                }.buttonStyle(.plain).help(expanded ? "Thu gọn thanh bên" : "Mở thanh bên")
            }
            .frame(maxWidth: .infinity).frame(height: 48)
            .padding(.horizontal, 6).padding(.top, 17).padding(.bottom, 31)
            ForEach(DashboardTab.allCases) { tab in
                if tab == .stats || tab == .settings {
                    Rectangle().fill(.white.opacity(0.09)).frame(height: 1).padding(.horizontal, 10).padding(.vertical, 14)
                }
                navigationItem(tab).padding(.vertical, 2)
            }
            Spacer(minLength: 8)
            if expanded {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Bộ gõ").font(Typography.bodySemibold)
                        Spacer()
                        Text("⌃ ⇧ Space").font(Typography.caption).foregroundStyle(Aura.muted)
                    }
                    HStack(spacing: 2) {
                        ForEach(TypingMode.allCases) { mode in
                            let selected = appState.config.typingMode == mode
                            Button { appState.setMode(mode) } label: {
                                Text(mode.shortBadge).font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(selected ? Color.white : Aura.muted)
                                    .frame(maxWidth: .infinity, minHeight: 28)
                                    .background {
                                        if selected {
                                            RoundedRectangle(cornerRadius: 8).fill(Aura.button)
                                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.27)))
                                        }
                                    }.contentShape(Rectangle())
                            }.buttonStyle(.plain).help(mode.displayName)
                        }
                    }.padding(3).background(Aura.well, in: RoundedRectangle(cornerRadius: 11))
                    HStack(spacing: 7) {
                        let on = appState.config.isInputEnabled && (appState.kodauIMStatus == .active || appState.isInterceptorRunning)
                        Circle().fill(on ? Aura.mint : Aura.dim).frame(width: 7, height: 7)
                            .shadow(color: on ? Aura.mint : .clear, radius: 4)
                        Text(on ? "Đang hoạt động" : (appState.config.isInputEnabled ? "Chưa kích hoạt" : "Đã tắt bộ gõ"))
                            .font(Typography.caption).foregroundStyle(Aura.muted)
                    }
                }
                .padding(12).auraPanel(16).padding(.bottom, 17)
            }
        }
        .padding(.horizontal, 14)
        .frame(width: expanded ? 220 : 82)
        .frame(maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(hex:0x10192F),Color(hex:0x0C1021),Color(hex:0x151630)],
            startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
        .overlay(alignment: .trailing) { Rectangle().fill(.white.opacity(0.085)).frame(width: 1).ignoresSafeArea() }
    }

    private func navigationItem(_ tab: DashboardTab) -> some View {
        let selected = appState.selectedTab == tab
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return Button { appState.selectedTab = tab } label: {
            HStack(spacing: 12) {
                Image(systemName: tab.iconName).font(.system(size: 16, weight: .medium))
                    .foregroundStyle(selected ? Aura.ice : Aura.muted).frame(width: 21)
                    .shadow(color: selected ? Aura.ice.opacity(0.58) : .clear, radius: 7)
                if expanded {
                    Text(tab.title).font(.system(size: 14, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected || hover == tab ? .white : Color(hex:0xC7CDE2))
                    Spacer(minLength: 0)
                    if tab == .voice { Text("⌃⌥D").font(Typography.caption).foregroundStyle(Aura.dim) }
                }
            }
            .padding(.horizontal, expanded ? 14 : 0)
            .frame(maxWidth: .infinity, minHeight: 43)
            .background {
                if selected {
                    shape.fill(LinearGradient(colors: [Color(hex:0x20486C),Color(hex:0x342F6E),Color(hex:0x3F295A)],
                        startPoint: .leading, endPoint: .trailing))
                        .overlay(shape.strokeBorder(Aura.spectrum.opacity(0.53)))
                        .shadow(color: Color.indigo.opacity(0.20), radius: 12, y: 4)
                } else {
                    shape.fill(.white.opacity(hover == tab ? 0.07 : 0))
                }
            }.contentShape(shape)
        }
        .buttonStyle(.plain).help(tab.title).accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onHover { inside in hover = inside ? tab : nil }
    }

    // MARK: - Attention callout (only when something needs action)

    private struct Attention {
        let icon: String
        let title: String
        let message: String?
        let actionTitle: String?
        let action: (() -> Void)?
    }

    private var attentionCallout: Attention? {
        if appState.isSecureInputActive {
            return Attention(
                icon: "lock.fill",
                title: "Đang tạm dừng để bảo vệ mật khẩu",
                message: appState.secureInputReason,
                actionTitle: nil,
                action: nil
            )
        }

        switch appState.kodauIMStatus {
        case .active:
            break
        case .enabledNotSelected:
            return Attention(
                icon: "exclamationmark.circle.fill",
                title: "Kodau chưa được chọn làm nguồn nhập",
                message: "Bạn có thể gõ thử ngay bên dưới mà không cần đổi nguồn nhập.",
                actionTitle: "Chọn Kodau",
                action: { appState.selectKodauIM() }
            )
        case .installedNotEnabled:
            return Attention(
                icon: "exclamationmark.circle.fill",
                title: "Thêm Kodau vào Input Sources",
                message: "Cài đặt Hệ thống → Bàn phím → Nguồn nhập → + → Kodau.",
                actionTitle: "Mở Input Sources",
                action: { appState.openInputSourcesSettings() }
            )
        case .notInstalled:
            return Attention(
                icon: "exclamationmark.circle.fill",
                title: "macOS chưa nhận bộ gõ Kodau",
                message: "Sau khi cài, đăng xuất rồi đăng nhập lại và thêm Kodau trong Bàn phím → Nguồn nhập.",
                actionTitle: "Mở Bàn phím",
                action: { appState.openInputSourcesSettings() }
            )
        }

        if appState.config.legacyEventTapEnabled && !appState.accessibilityGranted {
            return Attention(
                icon: "exclamationmark.circle.fill",
                title: "Chế độ cũ cần quyền Trợ năng",
                message: "Bật quyền trong Cài đặt Hệ thống → Quyền riêng tư & Bảo mật → Trợ năng.",
                actionTitle: "Cấp quyền",
                action: { appState.openAccessibilitySettings() }
            )
        }

        return nil
    }

    @ViewBuilder
    private var danglingInputSourceError: some View {
        if let error = appState.inputSourceErrorMessage {
            Text(error)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, Space.lg)
                .padding(.top, Space.xxs)
        }
    }

    // MARK: - Detail Content

    @ViewBuilder
    private var detailTabContent: some View {
        switch appState.selectedTab {
        case .typing:
            PlaygroundView()
        case .voice:
            VoiceSettings(voice: appState.voice)
        case .dictionary:
            DictionaryView()
        case .stats:
            StatsView()
        case .mistakes:
            MistakesView()
        case .settings:
            SettingsView()
        }
    }
}
