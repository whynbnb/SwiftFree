import SwiftUI
import AppKit

struct AboutView: View {
    @ObservedObject var settings: AppSettings

    private let repositoryURL = URL(string: "https://github.com/whynbnb/SwiftFree")!

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var appIcon: NSImage {
        NSApplication.shared.applicationIconImage
            ?? NSImage(systemSymbolName: "memorychip", accessibilityDescription: "SwiftFree")
            ?? NSImage()
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: appIcon)
                .resizable()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            Text("SwiftFree")
                .font(.system(size: 28, weight: .semibold))

            Text(settings.text("Version \(version)", zh: "版本 \(version)"))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(
                settings.text(
                    "A lightweight macOS memory monitor that separates genuinely used memory from reclaimable memory and ranks the top processes.",
                    zh: "一款轻量的 macOS 内存监视器，区分真实占用与可回收内存，并列出内存占用前列的进程。"
                )
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 320)

            Link(destination: repositoryURL) {
                Text("github.com/whynbnb/SwiftFree")
            }
            .font(.callout)

            Divider()

            Text(settings.text("Open source under the MIT License.", zh: "基于 MIT 许可证开源。"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(30)
        .frame(width: 420)
        .navigationTitle(settings.text("About SwiftFree", zh: "关于 SwiftFree"))
    }
}
