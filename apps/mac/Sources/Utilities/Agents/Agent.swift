import ConsoleKit
import Foundation

/// A coding agent that tells its own limits. Console asks the tool the user installed, which signs in by itself, so
/// Console never sees a key or goes online. Asking uses none of the plan.
enum Agent: String, CaseIterable, Sendable {
    case claude = "Claude"

    enum Answer: Equatable, Sendable {
        case limits(Limits)
        /// Signed out, or paid by use, so there are none.
        case none
    }

    /// Nil when it isn't installed or didn't answer.
    func ask() -> Answer? {
        guard let path else { return nil }
        return Command.ask(
            path, arguments, lines: lines, folders: Self.folders, environment: ["DISABLE_AUTOUPDATER": "1"],
            answer: Self.claude)
    }

    var path: String? {
        Self.folders.map { "\($0)/\(rawValue.lowercased())" }.first(where: FileManager.default.isExecutableFile)
    }

    /// Where their installers put them. Apps don't get the Terminal's own list.
    private static let folders = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin"]
            + [".claude/local", ".bun/bin", ".volta/bin", ".npm-global/bin"].map { "\(home)/\($0)" }
    }()

    private var arguments: [String] {
        switch self {
        // Without the user's plugins, hooks and servers, which would all start too.
        case .claude:
            [
                "-p", "--safe-mode", "--no-session-persistence", "--verbose",
                "--input-format", "stream-json", "--output-format", "stream-json",
            ]
        }
    }

    private var lines: [String] {
        switch self {
        case .claude:
            [
                #"{"type":"control_request","request_id":"start","request":{"subtype":"initialize"}}"#,
                #"{"type":"control_request","request_id":"limits","request":{"subtype":"get_usage"}}"#,
            ]
        }
    }

    // MARK: - What they answer

    static func claude(_ line: Data) -> Answer? {
        struct Reply: Decodable {
            let response: Response
            struct Response: Decodable {
                let request_id: String
                let response: Usage?
            }
            struct Usage: Decodable {
                let rate_limits_available: Bool
                let rate_limits: Windows?
            }
            struct Windows: Decodable {
                let five_hour: Window?
                let seven_day: Window?
            }
            struct Window: Decodable {
                let utilization: Double?
                let resets_at: String?

                var limit: Limits.Limit? {
                    utilization.map { .init(used: $0 / 100, resets: resets_at.flatMap(Self.date)) }
                }

                private static func date(_ text: String) -> Date? {
                    (try? Date(text, strategy: .iso8601))
                        ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
                }
            }
        }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: line).response, reply.request_id == "limits",
            let usage = reply.response
        else { return nil }
        guard usage.rate_limits_available else { return Answer.none }
        guard let windows = usage.rate_limits else { return nil }
        return found(Limits(session: windows.five_hour?.limit, week: windows.seven_day?.limit))
    }

    private static func found(_ limits: Limits) -> Answer {
        limits == Limits() ? .none : .limits(limits)
    }
}
