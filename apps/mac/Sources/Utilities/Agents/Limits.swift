import Foundation

/// How much of a plan's limits is used: the session's, which is five hours long, and the week's.
struct Limits: Codable, Equatable, Sendable {
    var session: Limit?
    var week: Limit?

    static let sessionLength: TimeInterval = 5 * 60 * 60
    static let weekLength: TimeInterval = 7 * 24 * 60 * 60

    static func percent(_ share: Double) -> String { "\(Int((min(max(share, 0), 1) * 100).rounded()))%" }

    struct Limit: Codable, Equatable, Sendable {
        /// From 0 to 1.
        let used: Double
        /// Nil while nothing has been used, so the clock hasn't started.
        let resets: Date?

        /// What's used is only known until it starts over.
        func isCurrent(at now: Date) -> Bool { resets.map { $0 > now } ?? true }

        /// How much of its time has passed. It lasts as long as `length`.
        func elapsed(of length: TimeInterval, at now: Date) -> Double? {
            resets.map { min(max(1 - $0.timeIntervalSince(now) / length, 0), 1) }
        }

        var percent: String { Limits.percent(used) }

        /// "4:30 PM", or "Wed" when it's more than a day away.
        func resetText(at now: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String? {
            guard let resets else { return nil }
            var style = Date.FormatStyle(locale: locale, timeZone: timeZone)
            style = resets.timeIntervalSince(now) < 24 * 60 * 60 ? style.hour().minute() : style.weekday(.abbreviated)
            // Its space before PM is a narrow one, which looks like none.
            return resets.formatted(style).replacing("\u{202F}", with: " ")
        }
    }
}
