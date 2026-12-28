import ConsoleKit
import Foundation
import Testing

@testable import Agents

/// What coding agents answer, and what the panel makes of it. With made-up answers: none of these start an agent.
@MainActor
final class AgentsTests {
    private let id = "AgentsTests.\(UUID().uuidString)"
    private var defaults: UserDefaults { UserDefaults(suiteName: id)! }
    deinit { UserDefaults.standard.removePersistentDomain(forName: id) }

    private let limits = Limits(
        session: .init(used: 0.04, resets: .now + 3600), week: .init(used: 0.11, resets: .now + 3 * 86400))

    private func agents(_ answer: @escaping @Sendable (Agent) -> Agent.Answer?) -> Agents {
        Agents(defaults: defaults, ask: answer)
    }

    // MARK: Reading answers

    @Test func readsClaude() {
        let line = #"""
            {"type":"control_response","response":{"subtype":"success","request_id":"limits","response":{"rate_limits_available":true,
            "rate_limits":{"five_hour":{"utilization":4,"resets_at":"2026-01-01T11:00:00+00:00"},
            "seven_day":{"utilization":10.8,"resets_at":"2026-01-03T03:00:00.250+00:00"},"seven_day_opus":null}}}}
            """#
        let session = Limits.Limit(used: 0.04, resets: Date(timeIntervalSince1970: 1_767_265_200))
        guard case .limits(let found) = Agent.claude(Data(line.utf8)) else { return #expect(Bool(false)) }
        #expect(found.session == session)
        #expect(found.week?.percent == "11%")
        #expect(found.week?.resets != nil)
    }

    @Test func claudePaidByUseHasNoLimits() {
        let line =
            #"{"response":{"request_id":"limits","response":{"rate_limits_available":false,"rate_limits":null}}}"#
        #expect(Agent.claude(Data(line.utf8)) == Agent.Answer.none)
    }

    @Test(arguments: [
        #"{"type":"system"}"#, #"{"response":{"request_id":"start","response":{}}}"#, "not JSON",
        #"{"response":{"request_id":"limits","error":"Unsupported"}}"#,
    ])
    func skipsWhatElseClaudeSays(line: String) {
        #expect(Agent.claude(Data(line.utf8)) == nil)
    }

    // MARK: What the panel shows

    @Test func isHiddenWithoutLimits() async {
        let agents = agents { _ in Agent.Answer.none }
        await agents.refresh()
        #expect(!agents.isShown)
        #expect(agents.meters.isEmpty && agents.notices.isEmpty)
    }

    @Test func remembersTheLastAnswer() async {
        let first = agents { [limits] in $0 == .claude ? .limits(limits) : nil }
        await first.refresh()
        #expect(first.meters.map(\.title) == ["Claude session", "Claude week"])
        #expect(first.meters.map(\.short) == ["4% used", "11% used"])
        #expect(first.notices.isEmpty)

        let second = agents { _ in nil }
        #expect(second.isShown)
        await second.refresh()
        #expect(second.meters.map(\.short) == ["4% used", "11% used"])
        #expect(second.notices.count == 1)
    }

    @Test func theMenuBarDrainsByBoth() async {
        let agents = agents { [limits] _ in .limits(limits) }
        #expect(agents.levels == nil)
        await agents.refresh()
        #expect(agents.levels == Levels(left: 0.96, right: 0.89, label: "Claude session 96% left, week 89% left"))
    }

    @Test func signingOutTakesItAway() async {
        await agents { [limits] _ in .limits(limits) }.refresh()
        let agents = agents { _ in Agent.Answer.none }
        #expect(agents.meters.count == 2)
        await agents.refresh()
        #expect(!agents.isShown && agents.levels == nil)
        #expect(!self.agents { _ in nil }.isShown)
    }

    @Test func aLimitThatStartedOverIsNotShownAsUsed() async {
        let agents = agents { _ in .limits(Limits(session: .init(used: 0.9, resets: .now - 60))) }
        await agents.refresh()
        #expect(agents.meters.first?.value == "…")
        #expect(agents.meters.first?.share == 0)
        #expect(agents.levels?.left == 1)
    }

    @Test func marksHowMuchTimeHasPassed() {
        let now = Date.now, hour = 3600.0
        let elapsed = { Limits.Limit(used: 0, resets: $0).elapsed(of: Limits.sessionLength, at: now) }
        #expect(elapsed(now + 5 * hour) == 0)
        #expect(elapsed(now + 2 * hour).map { abs($0 - 0.6) < 0.001 } == true)
        #expect(elapsed(now + 9 * hour) == 0)
        #expect(elapsed(nil) == nil)
    }

    @Test func saysWhenItStartsOver() {
        let now = Date(timeIntervalSince1970: 1_767_265_200)
        let text = { (after: Double) in
            Limits.Limit(used: 0, resets: now + after)
                .resetText(at: now, locale: Locale(identifier: "en_US"), timeZone: .gmt)
        }
        #expect(text(2 * 3600) == "1:00 PM")
        #expect(text(2 * 86400) == "Sat")
    }

    // MARK: Asking a tool

    /// Off the main thread, which other tests time things on.
    private func ask(_ script: String, limit: Duration = .seconds(5)) async -> String? {
        await Task.detached {
            Command.ask("/bin/sh", ["-c", script], lines: ["one", "two"], folders: [], limit: limit) {
                let line = String(decoding: $0, as: UTF8.self)
                return line.hasPrefix("got") ? line : nil
            }
        }.value
    }

    @Test func takesTheFirstLineItKnows() async {
        #expect(await ask("read a; echo hello; read b; echo got $a $b; sleep 60") == "got one two")
    }

    @Test func aToolThatQuitsOrHangsGivesNothing() async {
        #expect(await ask("exit 1") == nil)
        #expect(await ask("exec sleep 60", limit: .seconds(1)) == nil)
    }
}
