import SwiftUI
import AppKit

struct AboutView: View {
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

            Text("Version \(version)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("A lightweight macOS memory monitor that separates genuinely used memory from reclaimable memory.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 320)

            Link(destination: repositoryURL) {
                Text("github.com/whynbnb/SwiftFree")
            }
            .font(.callout)

            Divider()

            Text("Open source under the MIT License.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(30)
        .frame(width: 420)
    }
}
