//
//  PhoneSync.swift
//  timely Watch App
//
//  Receives today's events and the reminder settings from the iPhone app.
//

import Foundation
import WatchConnectivity

final class PhoneSync: NSObject {
    private let flow: ReminderFlow

    init(flow: ReminderFlow) {
        self.flow = flow
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// The JSON uses the same keys as the iPhone's `TimelyEvent`.
    private func apply(_ context: [String: Any]) {
        guard let data = context["events"] as? Data,
              let reminders = try? JSONDecoder().decode([WatchReminder].self, from: data)
        else { return }
        let leadTime = context["leadTimeMinutes"] as? Int ?? flow.leadTimeMinutes
        flow.update(reminders: reminders, leadTimeMinutes: leadTime)
    }
}

extension PhoneSync: WCSessionDelegate {
    /// The last context the iPhone sent is kept by the system, so the watch has
    /// its events at launch even if the iPhone is out of reach.
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        guard !context.isEmpty else { return }
        nonisolated(unsafe) let received = context
        Task { @MainActor in self.apply(received) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        nonisolated(unsafe) let received = applicationContext
        Task { @MainActor in self.apply(received) }
    }
}
