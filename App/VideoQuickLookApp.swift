import SwiftUI

/// The app only carries the Quick Look extension; its window explains how to turn it on.
@main
struct VideoQuickLookApp: App {
    @Environment(\.openURL) private var openURL

    var body: some Scene {
        Window("Video Quick Look", id: "main") {
            VStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .accessibilityHidden(true)
                Text("Video Quick Look").font(.title2.bold())
                Text("Select a video in Finder and press Space.\nIf nothing changes, turn the extension on under Quick Look in System Settings.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Extension Settings") {
                    openURL(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(32)
            .frame(width: 420)
        }
        .windowResizability(.contentSize)
    }
}
