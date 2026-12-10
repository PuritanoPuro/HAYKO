import SwiftUI

@main
struct HAYKOWatchApp: App {
    @StateObject private var store = WatchSessionStore()
    @State private var previewMatch = WatchMatch.preview
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-previewFinished") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "finished" {
                    FinishedPreviewContainer()
                } else if ProcessInfo.processInfo.arguments.contains("-previewConfirm") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "confirm" {
                    ConfirmPreviewContainer()
                } else if ProcessInfo.processInfo.arguments.contains("-previewKeeper") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "keeper" {
                    KeeperPreviewContainer()
                } else if ProcessInfo.processInfo.arguments.contains("-previewAssist") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "assist" {
                    AssistPreviewContainer()
                } else if ProcessInfo.processInfo.arguments.contains("-previewScorer") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "scorer" {
                    ScorerPreviewContainer()
                } else if ProcessInfo.processInfo.arguments.contains("-previewLive") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "live" {
                    LivePreviewContainer()
                } else if ProcessInfo.processInfo.arguments.contains("-previewStart") ||
                    ProcessInfo.processInfo.environment["HAYKO_PREVIEW"] == "start" {
                    NavigationStack {
                        StartMatchView(match: $previewMatch)
                    }
                } else {
                    RootView(match: $store.match)
                }
                #else
                RootView(match: $store.match)
                #endif
            }
            .environmentObject(store)
            .onAppear { store.requestSynchronization() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { store.requestSynchronization() }
            }
        }
    }
}

#if DEBUG
private struct LivePreviewContainer: View {
    @State private var match: WatchMatch = {
        var match = WatchMatch.preview
        match.status = .live
        match.startedAt = Date().addingTimeInterval(-1122)
        match.teams[0].score = 2
        match.teams[1].score = 1
        return match
    }()

    var body: some View {
        NavigationStack {
            LiveMatchView(match: $match)
        }
    }
}

private struct ScorerPreviewContainer: View {
    @State private var match = WatchMatch.preview
    @State private var draft = GoalDraft(scoringTeam: 0)
    @State private var flowActive = true

    var body: some View {
        NavigationStack {
            ScorerView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

private struct AssistPreviewContainer: View {
    @State private var match: WatchMatch
    @State private var draft: GoalDraft
    @State private var flowActive = true

    init() {
        let preview = WatchMatch.preview
        var draft = GoalDraft(scoringTeam: 0)
        draft.scorer = preview.teams[0].players[0]
        _match = State(initialValue: preview)
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            AssistView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

private struct KeeperPreviewContainer: View {
    @State private var match = WatchMatch.preview
    @State private var draft = GoalDraft(scoringTeam: 0)
    @State private var flowActive = true

    var body: some View {
        NavigationStack {
            KeeperView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

private struct ConfirmPreviewContainer: View {
    @State private var match: WatchMatch
    @State private var draft: GoalDraft
    @State private var flowActive = true

    init() {
        let preview = WatchMatch.preview
        var draft = GoalDraft(scoringTeam: 0)
        draft.scorer = preview.teams[0].players[1]
        draft.assist = preview.teams[0].players[2]
        draft.keeper = preview.teams[1].players[0]
        _match = State(initialValue: preview)
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            ConfirmGoalView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

private struct FinishedPreviewContainer: View {
    @State private var match: WatchMatch = {
        var preview = WatchMatch.preview
        preview.status = .finished
        preview.teams[0].score = 5
        preview.teams[1].score = 3
        return preview
    }()

    var body: some View {
        NavigationStack {
            FinishedMatchView(match: $match)
        }
    }
}
#endif
