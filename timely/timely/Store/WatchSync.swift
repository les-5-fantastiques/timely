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

    /// The latest events and settings, kept so they can be sent again once the watch
    /// can get them: when the session activates, or when the watch app gets installed.
    private var latest: [String: Any]?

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

    /// Why the connection to the watch couldn't start, from the system.
    private var activationError: String?

    /// Waits a few seconds for the connection to the watch to be ready (it starts at launch).
    func waitUntilActivated() async {
        guard WCSession.isSupported() else { return }
        for _ in 0..<25 where WCSession.default.activationState != .activated && activationError == nil {
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    /// Why the watch can't get the events right now, shown to the parents; `nil` when it can.
    var problem: String? {
        guard WCSession.isSupported() else { return String(localized: "This iPhone can't connect to an Apple Watch.") }
        let session = WCSession.default
        guard session.activationState == .activated else {
            if let activationError { return String(localized: "Can't connect to the watch: \(activationError)") }
            return String(localized: "Connecting to the watch…")
        }
        guard session.isPaired else { return String(localized: "No Apple Watch is paired with this iPhone.") }
        guard session.isWatchAppInstalled else { return String(localized: "Timely isn't installed on the watch yet. Install it from the Watch app on this iPhone.") }
        return nil
    }

    /// `settings`: reminder and voice settings, as property-list values
    /// (`leadTimeMinutes`, `holdMode`, `voiceSpeed`, `voiceIdentifier`).
    func send(events: [TimelyEvent], settings: [String: Any]) throws {
        guard WCSession.isSupported() else { return }
        var context = settings
        context["events"] = try JSONEncoder().encode(events)
        // The system skips a context equal to the last one; the date makes each sync count.
        context["sentAt"] = Date.now
        latest = context
        guard WCSession.default.activationState == .activated else { return }
        try WCSession.default.updateApplicationContext(context)
    }

    /// Sends the latest events again, e.g. the watch app was installed after the
    /// iPhone app last sent them (that send failed and nothing else changed since).
    fileprivate func resendLatest(on session: WCSession) {
        guard var context = latest, session.activationState == .activated,
              session.isPaired, session.isWatchAppInstalled
        else { return }
        context["sentAt"] = Date.now
        try? session.updateApplicationContext(context)
    }

    /// Photos already sent since the app launched, so each one goes only once
    /// (unless the watch asks for it again, or `resendAll`).
    private var sentPhotos: Set<String> = []
    /// Where the photos are, to answer the watch when it asks for missing ones.
    private var photosDirectory: URL?

    /// Sends the parents' photos the watch doesn't have yet (300×300 JPEGs, small).
    /// `resendAll` (Sync now) sends them again even if they were sent before.
    /// File transfers continue in the background and only work on real devices,
    /// not in the Simulator.
    func sendPhotos(named fileNames: [String], from directory: URL, resendAll: Bool = false) {
        photosDirectory = directory
        if resendAll { sentPhotos.subtract(fileNames) }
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
        let message = error?.localizedDescription
        Task { @MainActor in
            self.activationError = message
            if activationState == .activated { self.resendLatest(on: session) }
        }
    }

    /// The watch app was just installed (or the watch was paired): it gets the events right away.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.resendLatest(on: session) }
    }

    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        guard error != nil, let name = fileTransfer.file.metadata?["fileName"] as? String else { return }
        Task { @MainActor in self.photoTransferFailed(name) }
    }

    /// The watch lists the photos it doesn't have (lost transfer, watch app reinstalled…): send them again.
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        // Only file names, never paths, so nothing outside the photos folder can be sent.
        guard let missing = (userInfo["missingPhotos"] as? [String])?.map({ ($0 as NSString).lastPathComponent }) else { return }
        Task { @MainActor in
            guard let directory = self.photosDirectory else { return }
            self.sendPhotos(named: missing, from: directory, resendAll: true)
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Called when she switches to another watch: reconnect to the new one.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
