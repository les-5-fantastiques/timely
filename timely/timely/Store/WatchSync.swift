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

    /// `settings`: reminder and voice settings, as property-list values
    /// (`leadTimeMinutes`, `holdMode`, `voiceSpeed`, `voiceIdentifier`).
    func send(events: [TimelyEvent], settings: [String: Any]) throws {
        guard WCSession.isSupported() else { return }
        var context = settings
        context["events"] = try JSONEncoder().encode(events)
        // The system skips a context equal to the last one; the date makes each sync count.
        context["sentAt"] = Date.now
        guard WCSession.default.activationState == .activated else {
            pending = context
            return
        }
        try WCSession.default.updateApplicationContext(context)
    }

    /// Photos already sent since the app launched, so each one goes only once.
    private var sentPhotos: Set<String> = []

    /// Sends the parents' photos the watch doesn't have yet (300×300 JPEGs, small).
    /// File transfers continue in the background and only work on real devices,
    /// not in the Simulator.
    func sendPhotos(named fileNames: [String], from directory: URL) {
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated,
              WCSession.default.isWatchAppInstalled
        else { return }
        let inFlight = Set(WCSession.default.outstandingFileTransfers.compactMap { $0.file.metadata?["fileName"] as? String })
        for name in Set(fileNames) where !sentPhotos.contains(name) && !inFlight.contains(name) {
            let url = directory.appending(path: name)
            guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { continue }
            WCSession.default.transferFile(url, metadata: ["fileName": name])
            sentPhotos.insert(name)
        }
    }

    /// A photo that failed to arrive is sent again with the next sync.
    fileprivate func photoTransferFailed(_ fileName: String) {
        sentPhotos.remove(fileName)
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

    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        guard error != nil, let name = fileTransfer.file.metadata?["fileName"] as? String else { return }
        Task { @MainActor in self.photoTransferFailed(name) }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Called when she switches to another watch: reconnect to the new one.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
