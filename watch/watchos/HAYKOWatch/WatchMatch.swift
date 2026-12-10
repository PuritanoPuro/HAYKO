import Foundation
import SwiftUI

struct WatchPlayer: Identifiable, Hashable {
    let id: String
    let name: String
    let color: Color

    init(_ name: String, id: String = UUID().uuidString, color: Color) {
        self.id = id
        self.name = name
        self.color = color
    }
}

struct WatchTeam: Identifiable {
    let id: String
    var name: String
    var color: Color
    var players: [WatchPlayer]
    var score: Int

    init(name: String, id: String = UUID().uuidString, color: Color, players: [WatchPlayer], score: Int = 0) {
        self.id = id
        self.name = name
        self.color = color
        self.players = players
        self.score = score
    }
}

struct WatchGoal: Identifiable {
    let id: String
    let teamIndex: Int
    let scorer: WatchPlayer
    let assist: WatchPlayer?
    let keeper: WatchPlayer
    let ownGoal: Bool

    init(
        id: String = UUID().uuidString,
        teamIndex: Int,
        scorer: WatchPlayer,
        assist: WatchPlayer?,
        keeper: WatchPlayer,
        ownGoal: Bool
    ) {
        self.id = id
        self.teamIndex = teamIndex
        self.scorer = scorer
        self.assist = assist
        self.keeper = keeper
        self.ownGoal = ownGoal
    }
}

enum WatchMatchStatus {
    case scheduled, live, finished
}

struct WatchKeeperPlan {
    let mode: String
    let fixed: String?
    let order: [String]
    let minutes: Int

    static let manual = WatchKeeperPlan(mode: "manual", fixed: nil, order: [], minutes: 5)

    func predictedID(startedAt: Date?, now: Date) -> String? {
        if mode == "fixed" { return fixed }
        guard mode == "rotation", !order.isEmpty, let startedAt else { return nil }
        let seconds = max(0, Int(now.timeIntervalSince(startedAt)))
        return order[(seconds / (max(1, minutes) * 60)) % order.count]
    }

    func remainingSeconds(startedAt: Date?, now: Date) -> Int? {
        guard mode == "rotation", !order.isEmpty, let startedAt else { return nil }
        let duration = max(1, minutes) * 60
        let elapsed = max(0, Int(now.timeIntervalSince(startedAt)))
        return duration - (elapsed % duration)
    }
}

struct WatchMatch {
    var id: String
    var revision: Int
    var scheduledAt: Date
    var format: String
    var teams: [WatchTeam]
    var status: WatchMatchStatus
    var startedAt: Date?
    var goals: [WatchGoal]
    var keeperPlans: [WatchKeeperPlan] = [.manual, .manual]

    func predictedKeeper(team: Int, at date: Date = .now) -> WatchPlayer? {
        guard keeperPlans.indices.contains(team), teams.indices.contains(team),
              let id = keeperPlans[team].predictedID(startedAt: startedAt, now: date) else { return nil }
        return teams[team].players.first { $0.id == id }
    }

    func keeperCountdown(at date: Date = .now) -> String {
        guard let remaining = keeperPlans.compactMap({ $0.remainingSeconds(startedAt: startedAt, now: date) }).first else {
            return "--:--"
        }
        return String(format: "%02d:%02d", remaining / 60, remaining % 60)
    }

    static let empty = WatchMatch(
        id: "", revision: 0, scheduledAt: .now, format: "",
        teams: [
            WatchTeam(name: "", color: HAYKOTheme.mint, players: []),
            WatchTeam(name: "", color: HAYKOTheme.lime, players: [])
        ], status: .scheduled, startedAt: nil, goals: []
    )

    static let preview = WatchMatch(
        id: "00000000-0000-0000-0000-000000000001",
        revision: 0,
        scheduledAt: Calendar.current.date(byAdding: .minute, value: 12, to: .now)!,
        format: "5 contro 5",
        teams: [
            WatchTeam(name: "Falchi", color: HAYKOTheme.mint, players: [
                WatchPlayer("Filippo", id: "00000000-0000-0000-0001-000000000001", color: HAYKOTheme.mint),
                WatchPlayer("Lorenzo", id: "00000000-0000-0000-0001-000000000002", color: .orange),
                WatchPlayer("Andrea", id: "00000000-0000-0000-0001-000000000003", color: .blue),
                WatchPlayer("Matteo", id: "00000000-0000-0000-0001-000000000004", color: .purple),
                WatchPlayer("Davide", id: "00000000-0000-0000-0001-000000000005", color: .pink)
            ]),
            WatchTeam(name: "Lupi", color: HAYKOTheme.lime, players: [
                WatchPlayer("Marco", id: "00000000-0000-0000-0002-000000000001", color: HAYKOTheme.lime),
                WatchPlayer("Simone", id: "00000000-0000-0000-0002-000000000002", color: .cyan),
                WatchPlayer("Alessio", id: "00000000-0000-0000-0002-000000000003", color: .yellow),
                WatchPlayer("Riccardo", id: "00000000-0000-0000-0002-000000000004", color: .indigo),
                WatchPlayer("Federico", id: "00000000-0000-0000-0002-000000000005", color: .red)
            ])
        ],
        status: .scheduled,
        startedAt: nil,
        goals: []
    )
}

struct GoalDraft {
    var scoringTeam = 0
    var scorer: WatchPlayer?
    var assist: WatchPlayer?
    var keeper: WatchPlayer?
    var ownGoal = false
}
