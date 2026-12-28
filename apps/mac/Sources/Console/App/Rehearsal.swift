import AppKit
import ConsoleKit
import SwiftUI

/// Draws the panel's pages once, out of sight, soon after launch. The first time macOS loads the fonts, icons and
/// controls takes as long as everything else about opening the panel, so without this the first opening is the slowest.
@MainActor
enum Rehearsal {
    /// Out of the way of everything else that starts with Console.
    static let delay = Duration.seconds(1)

    static func run(_ console: Console) {
        // A card with live video tells it where it is, and this one is about to be gone.
        let utilities = console.utilities.filter { $0.cards.allSatisfy { $0.video == nil } }
        let pages = VStack {
            Header(title: "Console", isHome: true, updater: console.updater) {}
            HomePage(utilities: utilities, sections: Sections(utilities.map(\.name)))
            SettingsPage(login: console.login, updater: console.updater, hotkey: console.hotkey)
        }
        let view = NSHostingView(rootView: pages.panelFrame())
        // Tall enough for all of it, since what doesn't fit isn't drawn.
        view.frame.size = view.fittingSize
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = view
        // Glyphs are only loaded once they're drawn, which a window that's never shown leaves out.
        guard let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: picture)
    }
}
