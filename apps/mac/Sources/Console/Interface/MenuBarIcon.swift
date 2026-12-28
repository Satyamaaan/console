import AppKit
import ConsoleKit
import SwiftUI

/// The logo, with a small badge at its top-right while a utility runs something, such as Stim's bolt while it keeps
/// the Mac awake: deep yellow for Stim, red for Stim+. The first utility with something to show wins. The logo itself can
/// show levels, draining like a battery: its left half is what's left of the session, and its right half of the week.
struct MenuBarIcon: View {
    let utilities: [any Utility]
    let usage: MenuBarUsage

    private var status: Status? { utilities.lazy.compactMap(\.status).first }

    private var levels: Levels? { usage.isOn ? utilities.lazy.compactMap(\.levels).first : nil }

    var body: some View {
        Image(nsImage: Self.image(status, levels: levels))
            .accessibilityLabel(["Console", status?.label, levels?.label].compactMap(\.self).joined(separator: ", "))
    }

    /// Drawn when shown, so the logo takes the menu bar's own color in light and dark. A thin gap follows the
    /// badge's own outline, cut out of the logo so the two read apart at this size.
    static func image(_ status: Status?, levels: Levels? = nil) -> NSImage {
        let size = Theme.Size.menuBarIcon
        let badge = Theme.Size.menuBarBadge
        let gap = Theme.Size.menuBarGap
        let logo = Icon.logo.image(size: size)
        let image = NSImage(size: NSSize(width: size + Theme.Size.menuBarOverhang, height: size), flipped: false) {
            bounds in
            let place = NSRect(x: 0, y: 0, width: size, height: size), logo = tinted(logo, .labelColor)
            if let levels { fill(logo, in: place, by: levels) } else { logo.draw(in: place) }
            guard let status else { return true }
            let mark = status.icon.image(size: badge)
            let spot = NSRect(x: bounds.maxX - badge, y: bounds.maxY - badge, width: badge, height: badge)
            // The gap: the badge's shape, cut out in a ring of small offsets around it, so the menu bar shows through.
            // `draw(in:)` alone always paints; the operation has to go with each draw.
            for step in 0..<16 {
                let angle = Double(step) / 16 * 2 * .pi
                mark.draw(
                    in: spot.offsetBy(dx: gap * cos(angle), dy: gap * sin(angle)), from: .zero,
                    operation: .destinationOut, fraction: 1)
            }
            mark.draw(in: spot, from: .zero, operation: .destinationOut, fraction: 1)
            tinted(mark, status.tone == .strong ? Theme.Palette.badgeStrong : Theme.Palette.badgeOn).draw(in: spot)
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func fill(_ logo: NSImage, in place: NSRect, by levels: Levels) {
        let width = (place.width - Theme.Size.menuBarSplit) / 2, inset = Theme.Size.menuBarInset
        for (level, x) in [(levels.left, place.minX), (levels.right, place.maxX - width)] {
            let half = NSRect(x: x, y: place.minY, width: width, height: place.height)
            let level = min(max(level, 0), 1)
            let tall = level == 0 ? 0 : inset + max((place.height - 2 * inset) * level, Theme.Size.menuBarLeast)
            for (area, strength) in [
                (half, Theme.Palette.unfilled), (NSRect(x: x, y: place.minY, width: width, height: tall), 1),
            ] {
                NSGraphicsContext.saveGraphicsState()
                area.clip()
                logo.draw(in: place, from: .zero, operation: .copy, fraction: strength)
                NSGraphicsContext.restoreGraphicsState()
            }
        }
    }

    private static func tinted(_ image: NSImage, _ color: NSColor) -> NSImage {
        NSImage(size: image.size, flipped: false) { bounds in
            image.draw(in: bounds)
            color.set()
            bounds.fill(using: .sourceAtop)
            return true
        }
    }
}
