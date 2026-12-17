import SwiftUI

@main
struct SomaFMApp: App {
    @StateObject private var radio: Radio

    init() {
        let radio = Radio()
        _radio = StateObject(wrappedValue: radio)
        // Only reconnect when explicitly restarting an active listening session.
        if CommandLine.arguments.contains("--resume") {
            Task {
                await radio.prepare()
                if radio.state == .idle { radio.togglePlayback() }
            }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            RadioPanel(radio: radio)
                .task { await radio.prepare() }
        } label: {
            Image(nsImage: radio.state.active ? MenuIcon.playing : MenuIcon.idle)
                .accessibilityLabel("SomaFM")
                .help(radio.track ?? radio.selected?.title ?? "SomaFM")
        }
        .menuBarExtraStyle(.window)
    }
}

/// Wide strokes stay distinct even on a non-Retina menu bar.
@MainActor
enum MenuIcon {
    static let idle = waveform([6, 12, 18, 12, 6])
    static let playing = waveform([10, 18, 8, 16, 10])

    private static func waveform(_ heights: [CGFloat]) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { bounds in
            NSColor.black.setFill()
            for (index, height) in heights.enumerated() {
                let bar = NSRect(x: CGFloat(index) * 4, y: bounds.midY - height / 2, width: 2, height: height)
                NSBezierPath(roundedRect: bar, xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "SomaFM"
        return image
    }
}
