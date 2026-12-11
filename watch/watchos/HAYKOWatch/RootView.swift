import SwiftUI

struct RootView: View {
    @Binding var match: WatchMatch

    var body: some View {
        NavigationStack {
            switch match.status {
            case .scheduled:
                ScheduledMatchView(match: $match)
            case .live:
                LiveMatchView(match: $match)
            case .finished:
                FinishedMatchView(match: $match)
            }
        }
        .tint(HAYKOTheme.mint)
        .background(Color.black.ignoresSafeArea())
        .containerBackground(Color.black, for: .navigation)
        .preferredColorScheme(.dark)
    }
}

struct ScheduledMatchView: View {
    @Binding var match: WatchMatch
    @EnvironmentObject private var store: WatchSessionStore

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "EEEE HH:mm"
        return formatter.string(from: match.scheduledAt).capitalized
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Programmate")
                        .font(HAYKOFont.extraBold(10.5))
                        .foregroundStyle(HAYKOTheme.chalk)
                        .padding(.top, 2)

                    if match.id.isEmpty {
                        Text(emptyMessage)
                            .font(HAYKOFont.semibold(12))
                            .foregroundStyle(HAYKOTheme.muted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 76)
                        if store.syncState != .ready {
                            Button("Riprova") { store.requestSynchronization() }
                                .font(HAYKOFont.bold(10))
                                .foregroundStyle(HAYKOTheme.chalk)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .background(HAYKOTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    } else {
                        NavigationLink {
                            StartMatchView(match: $match)
                        } label: {
                            scheduledCard(
                                date: "PROSSIMA · \(dateText)",
                                home: match.teams[0].name,
                                away: match.teams[1].name,
                                highlighted: true
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
        .toolbar(.hidden, for: .navigationBar)
        .haykoScreen()
    }

    private var emptyMessage: String {
        switch store.syncState {
        case .ready: return "Nessuna partita amatoriale programmata"
        case .unpaired: return "Apri HAYKO e accedi sull'iPhone"
        case .waitingOnPhone: return "Sincronizzazione da completare sull'iPhone"
        case .unavailable: return "iPhone non raggiungibile"
        case .syncing, .local: return "Collegamento con iPhone in corso"
        }
    }

    private func scheduledCard(
        date: String,
        home: String,
        away: String,
        highlighted: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(date.uppercased())
                .font(HAYKOFont.semibold(6.5))
                .foregroundStyle(HAYKOTheme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            HStack(spacing: 5) {
                Capsule()
                    .fill(HAYKOTheme.lime)
                    .frame(width: 3, height: 21)

                VStack(alignment: .leading, spacing: 1) {
                    Text(home)
                    Text(away)
                }
                .font(HAYKOFont.bold(9))
                .foregroundStyle(HAYKOTheme.chalk)
                .lineLimit(1)

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(HAYKOTheme.chalk)
            }
            .frame(height: 28)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6.5)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .background(HAYKOTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(HAYKOTheme.lime, lineWidth: 1)
            }
        }
    }
}

struct StartMatchView: View {
    @Binding var match: WatchMatch
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: WatchSessionStore

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 4) {
                VStack(spacing: 2) {
                    Text("OGGI · \(match.scheduledAt.formatted(date: .omitted, time: .shortened))")
                        .font(HAYKOFont.semibold(6.5))
                        .foregroundStyle(HAYKOTheme.scheduled)

                    HStack(spacing: 9) {
                        Text(match.teams[0].name.uppercased())
                        Text("VS")
                            .font(HAYKOFont.semibold(6.5))
                            .foregroundStyle(HAYKOTheme.muted)
                        Text(match.teams[1].name.uppercased())
                    }
                    .font(HAYKOFont.extraBold(9.5))
                    .foregroundStyle(HAYKOTheme.chalk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(height: 29)
                }
                .frame(height: 44)

                Button {
                    store.startMatch(match)
                    match.startedAt = .now
                    match.status = .live
                    dismiss()
                } label: {
                    VStack(spacing: 6) {
                        Image("whistle-hayko")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 80, height: 80)

                        Text("Inizia la partita")
                            .font(HAYKOFont.extraBold(11))
                            .foregroundStyle(HAYKOTheme.chalk)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(HAYKOTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(HAYKOTheme.surfaceRaised, lineWidth: 1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .navigationTitle("Partita")
        .navigationBarTitleDisplayMode(.inline)
        .haykoScreen()
    }
}

struct LiveMatchView: View {
    @Binding var match: WatchMatch
    @State private var draft = GoalDraft()
    @State private var showingFinish = false
    @State private var navigationActive = false

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 0) {
                    header
                        .frame(height: 23)

                    Text(elapsed(at: context.date))
                        .font(HAYKOFont.bold(8))
                        .monospacedDigit()
                        .foregroundStyle(HAYKOTheme.mint)
                        .frame(width: 48, height: 18)
                        .background(HAYKOTheme.surface)
                        .clipShape(Capsule())

                    scoreBoard
                        .frame(height: max(72, proxy.size.height * 0.31))

                    HStack(spacing: 6) {
                        goalButton(teamIndex: 0)
                        goalButton(teamIndex: 1)
                    }
                    .frame(maxHeight: .infinity)
                    .padding(.bottom, 6)

                    keeperFooter(at: context.date)
                        .frame(height: 29)
                }
                .padding(.horizontal, 11)
                        .padding(.top, -5)
                .padding(.bottom, 6)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showingFinish) {
            FinishMatchView(match: $match)
        }
        .navigationDestination(isPresented: Binding(
            get: { navigationActive },
            set: { navigationActive = $0 }
        )) {
            ScorerView(match: $match, draft: $draft, flowActive: $navigationActive)
        }
        .haykoScreen()
    }

    private var header: some View {
        ZStack {
            Text("Partita")
                .font(HAYKOFont.extraBold(11.5))
                .foregroundStyle(HAYKOTheme.chalk)

            HStack {
                Spacer()

                Button { showingFinish = true } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 24)
                        .background(HAYKOTheme.danger)
                        .clipShape(Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Termina partita")
            }
        }
    }

    private var scoreBoard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                TeamNameLabel(team: match.teams[0], fontSize: 11.5, barOnTrailingEdge: false)
                TeamNameLabel(team: match.teams[1], fontSize: 11.5, barOnTrailingEdge: true)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Text("\(match.teams[0].score)")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text("—")
                    .font(HAYKOFont.regular(23))
                    .foregroundStyle(HAYKOTheme.muted)
                Text("\(match.teams[1].score)")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(HAYKOFont.extraBold(46))
            .monospacedDigit()
            .minimumScaleFactor(0.7)
            .foregroundStyle(HAYKOTheme.chalk)
        }
    }

    private func elapsed(at date: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(match.startedAt ?? date)))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func goalButton(teamIndex: Int) -> some View {
        Button {
            draft = GoalDraft(scoringTeam: teamIndex)
            navigationActive = true
        } label: {
            Image(systemName: "soccerball")
                .font(.system(size: 37, weight: .regular))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(HAYKOTheme.chalk)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .background(HAYKOTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(match.teams[teamIndex].color, lineWidth: 2)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Gol \(match.teams[teamIndex].name)")
    }

    private func keeperFooter(at date: Date) -> some View {
        HStack(spacing: 4) {
            Text(match.predictedKeeper(team: 0, at: date)?.name ?? "—")
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(match.keeperCountdown(at: date))
                .font(HAYKOFont.bold(9))
                .monospacedDigit()
                .foregroundStyle(HAYKOTheme.lime)
                .frame(width: 43, height: 21)
                .background(Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

            Text(match.predictedKeeper(team: 1, at: date)?.name ?? "—")
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(HAYKOFont.bold(7))
        .lineLimit(1)
        .minimumScaleFactor(0.72)
        .padding(.horizontal, 8)
        .background(HAYKOTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(HAYKOTheme.surfaceRaised, lineWidth: 0.75)
        }
    }

}

struct ScorerView: View {
    @Binding var match: WatchMatch
    @Binding var draft: GoalDraft
    @Binding var flowActive: Bool

    var body: some View {
        PlayerSelectionView(
            title: "Chi ha segnato?",
            subtitle: match.teams[draft.scoringTeam].name,
            players: match.teams[draft.scoringTeam].players,
            specialLabel: "AUTOGOL",
            specialDestination: {
                AnyView(OwnGoalScorerView(match: $match, draft: $draft, flowActive: $flowActive))
            }
        ) { player in
            draft.scorer = player
        } destination: {
            AssistView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

struct OwnGoalScorerView: View {
    @Binding var match: WatchMatch
    @Binding var draft: GoalDraft
    @Binding var flowActive: Bool

    private var defendingTeam: Int { 1 - draft.scoringTeam }

    var body: some View {
        PlayerSelectionView(
            title: "Autogol",
            subtitle: match.teams[defendingTeam].name,
            players: match.teams[defendingTeam].players
        ) { player in
            draft.ownGoal = true
            draft.scorer = player
            draft.assist = nil
        } destination: {
            KeeperView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

struct AssistView: View {
    @Binding var match: WatchMatch
    @Binding var draft: GoalDraft
    @Binding var flowActive: Bool

    var body: some View {
        PlayerSelectionView(
            title: "Chi ha fatto assist?",
            subtitle: "Gol · \(draft.scorer?.name ?? "—")",
            players: match.teams[draft.scoringTeam].players.filter { $0 != draft.scorer },
            optionalLabel: "Nessun assist",
            summaryBadge: true
        ) { player in
            draft.assist = player
        } destination: {
            KeeperView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

struct KeeperView: View {
    @Binding var match: WatchMatch
    @Binding var draft: GoalDraft
    @Binding var flowActive: Bool

    private var defendingTeam: Int { 1 - draft.scoringTeam }

    var body: some View {
        PlayerSelectionView(
            title: "Chi era in porta?",
            subtitle: "",
            players: match.teams[defendingTeam].players.sorted {
                $0.id == match.predictedKeeper(team: defendingTeam)?.id &&
                $1.id != match.predictedKeeper(team: defendingTeam)?.id
            },
            predictedKeeperID: match.predictedKeeper(team: defendingTeam)?.id,
            showsBadge: false
        ) { player in
            draft.keeper = player
        } destination: {
            ConfirmGoalView(match: $match, draft: $draft, flowActive: $flowActive)
        }
    }
}

struct PlayerSelectionView<Destination: View>: View {
    let title: String
    let subtitle: String
    let players: [WatchPlayer]
    var predictedKeeperID: String? = nil
    var optionalLabel: String? = nil
    var specialLabel: String? = nil
    var specialDestination: (() -> AnyView)? = nil
    var summaryBadge = false
    var showsBadge = true
    let select: (WatchPlayer?) -> Void
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 5) {
                if showsBadge {
                    Text(summaryBadge ? subtitle : subtitle.uppercased())
                        .font(HAYKOFont.bold(7))
                        .foregroundStyle(summaryBadge ? HAYKOTheme.lime : Color.black)
                        .padding(.horizontal, summaryBadge ? 9 : 16)
                        .frame(height: summaryBadge ? 20 : 18)
                        .background(summaryBadge ? HAYKOTheme.surface : HAYKOTheme.lime)
                        .clipShape(Capsule())
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
                    NavigationLink {
                        destination()
                            .onAppear { select(player) }
                    } label: {
                        playerRow(
                            player,
                            isKeeperSelection: !showsBadge,
                            isPredictedKeeper: !showsBadge && index == 0 && predictedKeeperID != nil
                        )
                    }
                    .buttonStyle(.plain)
                }

                if let optionalLabel {
                    NavigationLink {
                        destination().onAppear { select(nil) }
                    } label: {
                        Text(optionalLabel)
                            .font(HAYKOFont.bold(9))
                            .foregroundStyle(HAYKOTheme.muted)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(HAYKOTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if let specialLabel, let specialDestination {
                    NavigationLink {
                        specialDestination()
                    } label: {
                        Text(specialLabel)
                            .font(HAYKOFont.extraBold(9))
                            .foregroundStyle(HAYKOTheme.chalk)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(HAYKOTheme.surfaceRaised)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 11)
            .padding(.top, -5)
            .padding(.bottom, 8)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .haykoScreen()
    }

    private func playerRow(
        _ player: WatchPlayer,
        isKeeperSelection: Bool,
        isPredictedKeeper: Bool
    ) -> some View {
        HStack(spacing: 7) {
            Text(initials(for: player.name))
                .font(HAYKOFont.bold(7.5))
                .foregroundStyle(Color.black)
                .frame(width: 28, height: 28)
                .background(player.color)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 0) {
                Text(player.name)
                    .font(HAYKOFont.bold(10.5))
                    .foregroundStyle(HAYKOTheme.chalk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(isPredictedKeeper ? "Portiere previsto" : (isKeeperSelection ? "In campo" : "Seleziona"))
                    .font(HAYKOFont.regular(7))
                    .foregroundStyle(isPredictedKeeper ? HAYKOTheme.lime : HAYKOTheme.muted)
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            Image(systemName: "chevron.right")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(HAYKOTheme.chalk)
        }
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity, minHeight: 36)
        .background(HAYKOTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            if isPredictedKeeper {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(HAYKOTheme.lime, lineWidth: 1.5)
            }
        }
        .contentShape(Rectangle())
    }

    private func initials(for name: String) -> String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased()
    }
}

struct ConfirmGoalView: View {
    @Binding var match: WatchMatch
    @Binding var draft: GoalDraft
    @Binding var flowActive: Bool
    @EnvironmentObject private var store: WatchSessionStore
    @State private var saved = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 6) {
                summary(icon: .ball, label: draft.ownGoal ? "Autogol" : "Marcatore", name: draft.scorer?.name ?? "—")
                summary(
                    icon: draft.ownGoal ? .ownGoal : .boot,
                    label: draft.ownGoal ? "Tipo" : "Assistman",
                    name: draft.ownGoal ? "Autogol" : (draft.assist?.name ?? "Nessun assist")
                )
                summary(icon: .keeper, label: "Portiere", name: draft.keeper?.name ?? "—")

                Button {
                    guard !saved, let scorer = draft.scorer, let keeper = draft.keeper else { return }
                    saved = true
                    match.goals.append(WatchGoal(
                        teamIndex: draft.scoringTeam,
                        scorer: scorer,
                        assist: draft.assist,
                        keeper: keeper,
                        ownGoal: draft.ownGoal
                    ))
                    match.teams[draft.scoringTeam].score += 1
                    store.addGoal(to: match, draft: draft)
                    flowActive = false
                } label: {
                    Text(saved ? "SALVATO" : "CONFERMA GOL")
                        .font(HAYKOFont.extraBold(9))
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(HAYKOTheme.chalk)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(saved)
            }
            .padding(.horizontal, 11)
            .padding(.bottom, 8)
        }
        .navigationTitle("Conferma gol")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(saved)
        .haykoScreen()
    }

    private enum SummaryIcon {
        case ball, boot, keeper, ownGoal
    }

    private func summary(icon: SummaryIcon, label: String, name: String) -> some View {
        HStack(spacing: 8) {
            summaryIcon(icon)
                .foregroundStyle(HAYKOTheme.mint)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .font(HAYKOFont.regular(6.5))
                    .foregroundStyle(HAYKOTheme.muted)
                Text(name)
                    .font(HAYKOFont.bold(9.5))
                    .foregroundStyle(HAYKOTheme.chalk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer()
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, minHeight: 38)
        .background(HAYKOTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(HAYKOTheme.surfaceRaised, lineWidth: 0.75)
        }
    }

    @ViewBuilder
    private func summaryIcon(_ icon: SummaryIcon) -> some View {
        switch icon {
        case .ball:
            Image(systemName: "soccerball")
                .font(.system(size: 17, weight: .regular))
        case .boot:
            Image("football-boot")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .padding(2)
        case .keeper:
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 16, weight: .regular))
        case .ownGoal:
            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                .font(.system(size: 16, weight: .regular))
        }
    }
}

struct FinishMatchView: View {
    @Binding var match: WatchMatch
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: WatchSessionStore

    var body: some View {
        VStack(spacing: 15) {
            Image(systemName: "stop.circle.fill")
                .font(.system(size: 50))
                .foregroundStyle(HAYKOTheme.danger)
            Text("Terminare la partita?")
                .font(.headline.weight(.black))
                .multilineTextAlignment(.center)
            Button("TERMINA PARTITA", role: .destructive) {
                store.finishMatch(match)
                match.status = .finished
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(HAYKOTheme.danger)
            Button("Annulla") { dismiss() }
                .buttonStyle(.bordered)
        }
        .navigationBarBackButtonHidden()
        .haykoScreen()
    }
}

struct FinishedMatchView: View {
    @Binding var match: WatchMatch
    @EnvironmentObject private var store: WatchSessionStore

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(HAYKOTheme.mint)

            Text("PARTITA TERMINATA")
                .font(HAYKOFont.extraBold(9))
                .foregroundStyle(HAYKOTheme.mint)

            VStack(spacing: 2) {
                HStack(spacing: 12) {
                    TeamNameLabel(team: match.teams[0], fontSize: 10.5, barOnTrailingEdge: false)
                    TeamNameLabel(team: match.teams[1], fontSize: 10.5, barOnTrailingEdge: true)
                }
                .frame(maxWidth: .infinity)

                Text("\(match.teams[0].score) — \(match.teams[1].score)")
                    .font(HAYKOFont.extraBold(35))
                    .monospacedDigit()
                    .foregroundStyle(HAYKOTheme.chalk)
            }
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(HAYKOTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(HAYKOTheme.surfaceRaised, lineWidth: 0.75)
            }

            Button {
                match = .empty
                store.requestSynchronization()
            } label: {
                Text("TORNA ALLE PROGRAMMATE")
                    .font(HAYKOFont.extraBold(8.5))
                    .foregroundStyle(Color.black)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(HAYKOTheme.chalk)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .toolbar(.hidden, for: .navigationBar)
        .haykoScreen()
    }
}

private struct TeamNameLabel: View {
    let team: WatchTeam
    let fontSize: CGFloat
    let barOnTrailingEdge: Bool

    var body: some View {
        HStack(spacing: 4) {
            if !barOnTrailingEdge { colorBar }

            Text(team.name)
                .font(HAYKOFont.bold(fontSize))
                .foregroundStyle(HAYKOTheme.chalk)
                .lineLimit(1)
                .minimumScaleFactor(0.68)

            if barOnTrailingEdge { colorBar }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var colorBar: some View {
        Capsule()
            .fill(team.color)
            .frame(width: 3, height: fontSize + 4)
    }
}
