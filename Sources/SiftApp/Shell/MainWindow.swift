#if os(macOS)
import AppKit
import SwiftUI

/// Sift's main window. The menu bar and the side rail outlive it, so what they open may need the window back first.
@MainActor
final class MainWindow: ObservableObject {
    static let shared = MainWindow()
    /// A fixed name: macOS saves the window's place and size under it, and finds them again at the next launch.
    static let sceneID = "main"

    /// Grows when a new window is needed. Only the app's scenes can open one.
    @Published private(set) var requests = 0
    private let windows = NSHashTable<NSWindow>.weakObjects()
    private var waitsForUnhide = false

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didUnhideNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                guard MainWindow.shared.waitsForUnhide else { return }
                MainWindow.shared.waitsForUnhide = false
                MainWindow.shared.show()
            }
        }
    }

    /// The window in front, or one waiting in the Dock. Nil once it was closed.
    private var current: NSWindow? {
        NSApp.orderedWindows.first { windows.contains($0) && $0.isVisible }
            ?? windows.allObjects.first { $0.isVisible || $0.isMiniaturized }
    }

    var isOpen: Bool { current != nil }

    /// Brings the window forward, and opens a new one when it was closed.
    func show() {
        // The windows of a hidden app count as closed until macOS has shown them again.
        guard !NSApp.isHidden else {
            waitsForUnhide = true
            NSApp.unhide(nil)
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        guard let window = current else {
            requests += 1
            return
        }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }

    fileprivate func note(_ window: NSWindow) {
        windows.add(window)
    }
}

/// Sits behind the main window's content and tells `MainWindow` which window that is.
struct MainWindowMarker: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { MarkerView() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class MarkerView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { MainWindow.shared.note(window) }
        }
    }
}
#endif
