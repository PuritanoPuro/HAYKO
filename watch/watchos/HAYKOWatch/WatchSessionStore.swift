import Combine
import Foundation
import SwiftUI
@preconcurrency import WatchConnectivity

/// Owns the watch state and the durable command outbox. Transport delivery is
/// not considered a domain acknowledgement: commands leave the outbox only
/// when the iPhone relay returns their ids in `ackIds`.
final class WatchSessionStore: NSObject, ObservableObject, WCSessionDelegate, @unchecked Sendable {
    enum SyncState: Equatable {
        case local, syncing, ready, unavailable, unpaired, waitingOnPhone
    }

    @Published var match: WatchMatch {
        didSet { persistLocalMatch() }
    }
    @Published private(set) var syncState: SyncState = .local

    private let defaults = UserDefaults.standard
    private let snapshotKey = "hayko-watch-snapshot-v1"
    private let localMatchKey = "hayko-watch-local-match-v1"
    private let outboxKey = "hayko-watch-outbox-v1"
    private var outbox: [[String: Any]] = []
    private var requestInFlight = false
    private var deferredRequestPending = false
    private var session: WCSession?

    override init() {
        match = WatchMatch.empty
        super.init()
        restoreLocalMatch()
        restoreOutbox()
        activateSession()
    }

    func startMatch(_ current: WatchMatch) {
        enqueue(type: "start_match", matchID: current.id, payload: [:])
    }

    func addGoal(to current: WatchMatch, draft: GoalDraft) {
        var payload: [String: Any] = [
            "team": draft.scoringTeam,
            "ownGoal": draft.ownGoal,
        ]
        if let scorer = draft.scorer { payload["scorerId"] = scorer.id }
        if let assist = draft.assist, !draft.ownGoal { payload["assistId"] = assist.id }
        if let keeper = draft.keeper { payload["keeperId"] = keeper.id }
        enqueue(type: "add_goal", matchID: current.id, payload: payload)
    }

    func finishMatch(_ current: WatchMatch) {
        enqueue(type: "end_match", matchID: current.id, payload: [:])
    }

    func requestSynchronization() {
        sendPendingCommands()
    }

    private func enqueue(type: String, matchID: String, payload: [String: Any]) {
        let command: [String: Any] = [
            "version": 1,
            "id": UUID().uuidString,
            "type": type,
            "matchId": matchID,
            "createdAt": ISO8601DateFormatter().string(from: Date()),
            "payload": payload,
        ]
        outbox.append(command)
        persistOutbox()
        sendPendingCommands()
    }

    private func activateSession() {
        guard WCSession.isSupported() else {
            syncState = .unavailable
            return
        }
        let session = WCSession.default
        self.session = session
        session.delegate = self
        session.activate()
    }

    private func sendPendingCommands() {
        guard let session, session.activationState == .activated else { return }
        guard !requestInFlight else { return }
        let request: [String: Any] = [
            "method": "SYNC",
            "params": ["commands": outbox],
        ]
        guard let requestData = try? JSONSerialization.data(withJSONObject: request) else { return }
        syncState = .syncing
        requestInFlight = true
        NSLog("HAYKO_WATCH: sincronizzazione richiesta, iPhone raggiungibile %@, comandi %ld",
              session.isReachable.description, outbox.count)

        if session.isReachable {
            session.sendMessage(request, replyHandler: { [weak self] reply in
                guard let data = reply["haykoReplyData"] as? Data else { return }
                DispatchQueue.main.async {
                    self?.requestInFlight = false
                    self?.applyRelayReplyData(data)
                }
            }, errorHandler: { [weak self] error in
                DispatchQueue.main.async {
                    NSLog("HAYKO_WATCH: invio interattivo fallito: %@", error.localizedDescription)
                    self?.requestInFlight = false
                    self?.queueDeferred(requestData)
                }
            })
        } else {
            requestInFlight = false
            queueDeferred(requestData)
        }
    }

    private func queueDeferred(_ requestData: Data) {
        syncState = .unavailable
        guard !deferredRequestPending else { return }
        deferredRequestPending = true
        session?.transferUserInfo(["haykoRequestData": requestData])
        NSLog("HAYKO_WATCH: iPhone non raggiungibile, richiesta accodata")
    }

    private func applyRelayReplyData(_ data: Data) {
        guard let reply = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        applyRelayReply(reply)
    }

    private func applyRelayReply(_ reply: [String: Any]) {
        deferredRequestPending = false
        let result = (reply["result"] as? [String: Any]) ?? reply
        acknowledge(result["ackIds"] as? [String] ?? [])
        let discardedIds = result["discardedIds"] as? [String] ?? []
        discardUnsupported(discardedIds)
        let status = result["status"] as? String ?? "unavailable"
        NSLog("HAYKO_WATCH: risposta iPhone %@, ack %ld", status, (result["ackIds"] as? [String] ?? []).count)
        if !discardedIds.isEmpty {
            NSLog("HAYKO_WATCH: scartati %ld comandi di leghe non supportate", discardedIds.count)
        }
        if status == "unpaired" {
            match = .empty
            defaults.removeObject(forKey: snapshotKey)
        }
        if let snapshot = result["snapshot"] as? [String: Any] {
            apply(snapshot: snapshot)
        }
        switch status {
        case "ready": syncState = .ready
        case "unpaired": syncState = .unpaired
        case "syncing": syncState = .waitingOnPhone
        default: syncState = .unavailable
        }
        if !outbox.isEmpty, !(result["ackIds"] as? [String] ?? []).isEmpty || !discardedIds.isEmpty {
            sendPendingCommands()
        }
    }

    private func acknowledge(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let acknowledged = Set(ids)
        outbox.removeAll { command in
            guard let id = command["id"] as? String else { return false }
            return acknowledged.contains(id)
        }
        persistOutbox()
    }

    private func discardUnsupported(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let unsupported = Set(ids)
        outbox.removeAll { command in
            guard let id = command["id"] as? String else { return false }
            return unsupported.contains(id)
        }
        persistOutbox()
    }

    private func apply(snapshot: [String: Any]) {
        if let decoded = Self.decodeSnapshot(snapshot) {
            match = decoded
        } else if snapshot["match"] is NSNull {
            // Conserva il riepilogo finché l'utente non torna alle programmate.
            if match.status != .finished { match = .empty }
        } else {
            return
        }
        if JSONSerialization.isValidJSONObject(snapshot),
           let data = try? JSONSerialization.data(withJSONObject: snapshot) {
            defaults.set(data, forKey: snapshotKey)
        }
    }

    private func restoreOutbox() {
        guard let data = defaults.data(forKey: outboxKey),
              let value = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return }
        outbox = value
    }

    private func persistOutbox() {
        guard JSONSerialization.isValidJSONObject(outbox),
              let data = try? JSONSerialization.data(withJSONObject: outbox) else { return }
        defaults.set(data, forKey: outboxKey)
    }

    private func restoreLocalMatch() {
        if let data = defaults.data(forKey: snapshotKey),
           let snapshot = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let decoded = Self.decodeSnapshot(snapshot) {
            match = decoded
            return
        }
    }

    private func persistLocalMatch() {
        let value: [String: Any] = [
            "id": match.id,
            "revision": match.revision,
            "status": Self.statusString(match.status),
            "startedAt": match.startedAt.map { ISO8601DateFormatter().string(from: $0) } ?? "",
            "scoreA": match.teams.first?.score ?? 0,
            "scoreB": match.teams.dropFirst().first?.score ?? 0,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: value) else { return }
        defaults.set(data, forKey: localMatchKey)
    }

    private static func decodeSnapshot(_ snapshot: [String: Any]) -> WatchMatch? {
        guard let raw = snapshot["match"] as? [String: Any],
              let id = raw["id"] as? String,
              let names = raw["names"] as? [String], names.count >= 2,
              let teamIDs = raw["teams"] as? [[String]], teamIDs.count >= 2 else { return nil }

        let playerRows = snapshot["players"] as? [[String: Any]] ?? []
        let playerMap = Dictionary(uniqueKeysWithValues: playerRows.compactMap { row -> (String, [String: Any])? in
            guard let id = row["id"] as? String else { return nil }
            return (id, row)
        })
        let teamColors = raw["teamColors"] as? [Int] ?? [0x69d4a5, 0xe3f24a]
        let planRows = raw["keepers"] as? [[String: Any]] ?? []
        let plans = (0..<2).map { index -> WatchKeeperPlan in
            guard planRows.indices.contains(index) else { return .manual }
            let row = planRows[index]
            return WatchKeeperPlan(
                mode: row["mode"] as? String ?? "manual",
                fixed: row["fixed"] as? String,
                order: row["order"] as? [String] ?? [],
                minutes: row["minutes"] as? Int ?? 5
            )
        }
        let palette = [0x69d4a5, 0xff7a3d, 0x8ebcff, 0xe3f24a, 0xd86bea]

        func players(_ ids: [String]) -> [WatchPlayer] {
            ids.enumerated().map { index, id in
                let row = playerMap[id]
                let color = row?["color"] as? Int ?? palette[index % palette.count]
                return WatchPlayer(row?["name"] as? String ?? "Giocatore", id: id, color: colorValue(color))
            }
        }

        let goals = (raw["goals"] as? [[String: Any]] ?? []).filter { !($0["voided"] as? Bool ?? false) }
        let status = status(raw["status"] as? String)
        let scheduledAt = Self.date(raw["scheduledAt"]) ?? Date()
        let startedAt = Self.date(raw["startedAt"])

        return WatchMatch(
            id: id,
            revision: snapshot["revision"] as? Int ?? 0,
            scheduledAt: scheduledAt,
            format: String(describing: raw["format"] ?? "5 contro 5"),
            teams: [
                WatchTeam(name: names[0], color: colorValue(teamColors[safe: 0] ?? 0x69d4a5), players: players(teamIDs[0]), score: goals.filter { ($0["team"] as? Int) == 0 }.count),
                WatchTeam(name: names[1], color: colorValue(teamColors[safe: 1] ?? 0xe3f24a), players: players(teamIDs[1]), score: goals.filter { ($0["team"] as? Int) == 1 }.count),
            ],
            status: status,
            startedAt: startedAt,
            goals: [],
            keeperPlans: plans
        )
    }

    private static func date(_ value: Any?) -> Date? {
        guard let string = value as? String else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }

    private static func status(_ value: String?) -> WatchMatchStatus {
        switch value {
        case "live": return .live
        case "finished": return .finished
        default: return .scheduled
        }
    }

    private static func statusString(_ value: WatchMatchStatus) -> String {
        switch value {
        case .scheduled: return "scheduled"
        case .live: return "live"
        case .finished: return "finished"
        }
    }

    private static func colorValue(_ rgb: Int) -> Color {
        Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            NSLog("HAYKO_WATCH: attivazione %@, companion installata %@, iPhone raggiungibile %@, sblocco richiesto %@",
                  String(describing: activationState.rawValue), session.isCompanionAppInstalled.description,
                  session.isReachable.description, session.iOSDeviceNeedsUnlockAfterRebootForReachability.description)
            self.syncState = error == nil ? .local : .unavailable
            if error == nil { self.sendPendingCommands() }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        NSLog("HAYKO_WATCH: iPhone raggiungibile %@", session.isReachable.description)
        guard session.isReachable else { return }
        DispatchQueue.main.async { [weak self] in self?.sendPendingCommands() }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let data = message["haykoReplyData"] as? Data else { return }
        DispatchQueue.main.async { [weak self] in self?.applyRelayReplyData(data) }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["haykoSnapshotData"] as? Data else { return }
        DispatchQueue.main.async { [weak self] in
            guard let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            self?.apply(snapshot: value)
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo["haykoReplyData"] as? Data else { return }
        DispatchQueue.main.async { [weak self] in self?.applyRelayReplyData(data) }
    }
}

private extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
