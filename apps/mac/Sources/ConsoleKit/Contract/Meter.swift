/// One live reading in plain units, such as "31/64 GB used" or "23%", drawn as a card with its icon, or as a bar.
public struct Meter: Identifiable {
    public let icon: Icon
    public let title: String
    public let value: String
    /// The value where there's less room, such as "31/64 GB".
    public let short: String
    /// How full it is, from 0 to 1. Nil for one that isn't part of a whole.
    public let share: Double?
    /// Draws the share as a picture, with the value under its name. The number itself is then only for VoiceOver.
    public var isPicture = false
    /// How much of its time has passed, from 0 to 1, marked on the picture to compare the share with.
    public var elapsed: Double?
    public var id: String { title }

    public init(icon: Icon, title: String, value: String, short: String? = nil, share: Double? = nil) {
        self.icon = icon
        self.title = title
        self.value = value
        self.short = short ?? value
        self.share = share
    }
}
