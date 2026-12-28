/// Two levels the menu bar icon can show, each from 0 to 1, such as how much of a session and a week is left. It drains as
/// they go down, like a battery.
public struct Levels: Equatable, Sendable {
    public let left: Double
    public let right: Double
    /// Read by VoiceOver after "Console".
    public let label: String

    public init(left: Double, right: Double, label: String) {
        self.left = left
        self.right = right
        self.label = label
    }
}
