//
//  WatchSync.swift
//  timely
//
//  Sends today's events (with the icons the parents picked) and the reminder
//  settings to the watch. Application context always keeps only the latest
//  copy, and the watch gets it even if it was asleep when it was sent.
//

import Foundation
import WatchConnectivity

final class WatchSync: NSObject {
    static let shared = WatchSync()

    /// What to send once the session is ready, if `send` was called before activation.
    private var pending: [String: Any]?

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// True when a watch is paired and the Timely watch app is installed on it.
    var isWatchAppInstalled: Bool {
        WCSession.isSupported() && WCSession.default.isPaired && WCSession.default.isWatchAppInstalled
    }

    func send(events: [TimelyEvent], leadTimeMinutes: Int) throws {
        guard WCSession.isSupported() else { return }
        let context: [String: Any] = [
            "events": try JSONEncoder().encode(events),
            "leadTimeMinutes": leadTimeMinutes,
            // The system skips a context equal to the last one; the date makes each sync count.
            "sentAt": Date.now
        ]
        guard WCSession.default.activationState == .activated else {
            pending = context
            return
        }
        try WCSession.default.updateApplicationContext(context)
    }
}

extension WatchSync: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        Task { @MainActor in
            if let pending = self.pending {
                try? session.updateApplicationContext(pending)
                self.pending = nil
            }
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Called when she switches to another watch: reconnect to the new one.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
