import ConsoleKit
import Foundation
import Observation

/// How much of each coding agent's plan is used, this session and this week. It asks while the panel is open, and now and
/// then while the menu bar icon shows it. The section is there only for someone who has limits.
@MainActor
@Observable
public final class Agents: Utility {
    public let name = "Agents"
    public let icon = Icon.agents
    /// The last answer from each. Kept for next time, so opening the panel shows it right away.
    private var limits: [Agent: Limits] = [:]
    private var failed: Set<Agent> = []
    /// Its own value, so the page follows it alone and not every reading.
    public private(set) var isShown = false
    /// When the readings are from, so the time marked on them moves along.
    private var now = Date.now
    /// What the menu bar shows. Set only when it changes, since each change draws the icon again.
    public private(set) var levels: Levels?
    @ObservationIgnored private var isOpen = false
    @ObservationIgnored private var isFollowed = false
    @ObservationIgnored private var asked: ContinuousClock.Instant?
    @ObservationIgnored private var refreshing: Task<Void, Never>?
    @ObservationIgnored private var asking: Task<Void, Never>?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let ask: @Sendable (Agent) -> Agent.Answer?
    /// Asking starts the agent's own tool, so opening the panel again soon after keeps the last answer.
    private static let shelfLife = Duration.seconds(60)
    private static let interval = Duration.seconds(120)
    private static let closedInterval = Duration.seconds(300)

    public convenience init() { self.init(defaults: .standard) { $0.ask() } }

    init(defaults: UserDefaults, ask: @escaping @Sendable (Agent) -> Agent.Answer?) {
        self.defaults = defaults
        self.ask = ask
        for agent in Agent.allCases {
            limits[agent] = defaults.data(forKey: Self.key(agent)).flatMap {
                try? JSONDecoder().decode(Limits.self, from: $0)
            }
        }
        isShown = !limits.isEmpty
        measure()
    }

    public var meters: [Meter] {
        let claude = limits[.claude]
        return [
            claude?.session.map {
                Meter(icon: .claude, title: "Claude session", limit: $0, length: Limits.sessionLength, now: now)
            },
            claude?.week.map {
                Meter(icon: .claude, title: "Claude week", limit: $0, length: Limits.weekLength, now: now)
            },
        ].compactMap(\.self)
    }

    public var notices: [Notice] {
        Agent.allCases.filter { failed.contains($0) && limits[$0] != nil }.map {
            Notice("\($0.rawValue) didn’t share its limits. Check your connection")
        }
    }

    public func panelDidOpen() {
        isOpen = true
        measure()
        keepCurrent()
    }

    public func panelDidClose() {
        isOpen = false
        keepCurrent()
    }

    public func follow(_ isFollowed: Bool) {
        self.isFollowed = isFollowed
        keepCurrent()
    }

    private func keepCurrent() {
        refreshing?.cancel()
        refreshing = nil
        guard isOpen || isFollowed else { return }
        refreshing = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                // Without limits there's nothing for the menu bar to follow, until the panel opens again.
                guard let self, isOpen || isShown else { return }
                let wait = isOpen ? Self.interval : Self.closedInterval
                try? await Task.sleep(for: wait)
            }
        }
    }

    /// An answer on its way when the panel closes is still taken, so it's there the next time.
    public func refresh() async {
        if let asking { return await asking.value }
        defer { measure() }
        if let asked, .now - asked < Self.shelfLife { return }
        asked = .now
        let task = Task {
            await withTaskGroup { group in
                for agent in Agent.allCases {
                    group.addTask(priority: .utility) { [ask] in (agent, ask(agent)) }
                }
                for await (agent, answer) in group { take(answer, from: agent) }
            }
        }
        asking = task
        await task.value
        asking = nil
    }

    private func take(_ answer: Agent.Answer?, from agent: Agent) {
        switch answer {
        case .limits(let found):
            limits[agent] = found
            failed.remove(agent)
            defaults.set(try? JSONEncoder().encode(found), forKey: Self.key(agent))
        case .some(.none):
            limits[agent] = nil
            failed.remove(agent)
            defaults.removeObject(forKey: Self.key(agent))
        case nil:
            failed.insert(agent)
        }
        isShown = !limits.isEmpty
    }

    /// A limit that started over counts as all left until the next answer.
    private func measure() {
        now = .now
        var new: Levels?
        if let claude = limits[.claude] {
            let left = [claude.session, claude.week].map { limit in
                limit.map { $0.isCurrent(at: now) ? 1 - $0.used : 1 }
            }
            let label = zip(["Claude session", "week"], left).compactMap { name, left in
                left.map { "\(name) \(Limits.percent($0)) left" }
            }
            new = Levels(left: left[0] ?? 1, right: left[1] ?? 1, label: label.joined(separator: ", "))
        }
        if levels != new { levels = new }
    }

    private static func key(_ agent: Agent) -> String { "agents.\(agent.rawValue)" }
}

private extension Meter {
    init(icon: Icon, title: String, limit: Limits.Limit, length: TimeInterval, now: Date) {
        guard limit.isCurrent(at: now) else {
            self.init(icon: icon, title: title, value: "…", share: 0)
            isPicture = true
            return
        }
        self.init(
            icon: icon, title: title, value: limit.resetText(at: now).map { "Resets \($0)" } ?? "Not started",
            short: "\(limit.percent) used", share: limit.used)
        isPicture = true
        elapsed = limit.elapsed(of: length, at: now)
    }
}
