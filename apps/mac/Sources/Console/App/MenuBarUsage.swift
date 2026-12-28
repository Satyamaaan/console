import ConsoleKit

/// Showing how much is left on the menu bar icon, which can be turned off. While it's on, the utilities keep that number
/// current with the panel closed too.
@MainActor
final class MenuBarUsage {
    private let control: Switch

    init(follow: @escaping @MainActor (Bool) -> Void) {
        control = Switch(
            id: "usage", startsOn: true, turnOn: { follow(true) }, turnOff: { follow(false) }, resume: { follow(true) })
    }

    var isOn: Bool { control.isOn }

    var card: Card {
        control.card(glyph: .icon(.agents), title: "Claude limits in menu bar", detail: "Session & week")
    }
}
