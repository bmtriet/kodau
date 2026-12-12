import SwiftUI
import AppKit

/// Credits are embedded at build time. The input method never contacts sponsors.
struct KodauAbout: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "Phiên bản \(version) · Bản dựng \(build)"
    }
    private let partners: [URL] = (Bundle.main.urls(forResourcesWithExtension: "png",
        subdirectory: "Sponsors") ?? []).sorted { $0.lastPathComponent < $1.lastPathComponent }

    var body: some View {
        VStack(spacing: 14) {
            AuraArtwork(orbOnly: true, animated: false).frame(width: 72, height: 72)
            Text("koDau").font(.system(size: 32, weight: .bold, design: .rounded))
            Text(version).foregroundStyle(Aura.muted)
            Text("Gõ không dấu. Vẫn trọn ý.").font(.headline)
            Divider()
            Text("Nhà tài trợ").font(.headline)
            if partners.isEmpty {
                Text("Cảm ơn những người dùng đã góp ý để koDau ngày càng hiểu tiếng Việt hơn.")
                    .foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView {
                    LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 16) {
                        ForEach(partners, id: \.self) { url in
                            if let logo = NSImage(contentsOf: url) {
                                Image(nsImage: logo).resizable().scaledToFit()
                                    .frame(maxWidth: 140, maxHeight: 44)
                                    .accessibilityLabel(url.deletingPathExtension().lastPathComponent)
                            }
                        }
                    }
                }.frame(height: 110)
            }
            Link("Đồng hành cùng koDau", destination: URL(string: "https://kodau.mttp.com.vn/#dong-hanh")!)
                .foregroundStyle(Aura.ice)
        }
        .multilineTextAlignment(.center).padding(32).padding(.top, 8).frame(width: 432)
        .background(AuraBackdrop()).preferredColorScheme(.dark)
    }
}
