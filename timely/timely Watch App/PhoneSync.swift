//
//  PhoneSync.swift
//  timely Watch App
//
//  Receives the upcoming events, the reminder settings and the parents'
//  photos from the iPhone app. Created by the app at launch, so it also works
//  when watchOS wakes the app in the background to deliver them: the
//  notifications get scheduled even if she never opens the app.
//

import Foundation
import Observation
import UIKit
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
        else {
            debugLog("events from the iPhone couldn't be read")
            return
        }
        let leadTime = context["leadTimeMinutes"] as? Int ?? flow.leadTimeMinutes
        let holdMode = (context["holdMode"] as? String).flatMap(HoldMode.init(rawValue:)) ?? flow.holdMode
        var voice = flow.voice
        if let speed = context["voiceSpeed"] as? String { voice.speed = speed }
        if let identifier = context["voiceIdentifier"] as? String {
            // Empty means "the most natural voice".
            voice.identifier = identifier.isEmpty ? nil : identifier
        }
        flow.update(reminders: reminders, leadTimeMinutes: leadTime, holdMode: holdMode, voice: voice)
        requestMissingPhotos(for: reminders)
    }

    /// Asks the iPhone again for the photos these events use that aren't on the watch
    /// (a transfer got lost, or the watch app was reinstalled). Queued by the system,
    /// so it reaches the iPhone even if it's out of range right now.
    private func requestMissingPhotos(for reminders: [WatchReminder]) {
        let missing = Set(reminders.compactMap(\.imageFileName)).filter { !WatchPhotos.exists($0) }
        guard !missing.isEmpty, WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(["missingPhotos": missing.sorted()])
    }

    /// Keeps a background wake-up going until everything the iPhone sent has arrived
    /// (watchOS ends the app's background time when this returns).
    nonisolated static func waitForPendingContent() async {
        for _ in 0..<20 where WCSession.default.hasContentPending {
            try? await Task.sleep(for: .milliseconds(500))
        }
        // Lets the main actor apply what just arrived and schedule the notifications.
        try? await Task.sleep(for: .seconds(1))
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

    /// A photo the parents picked. The system deletes the received file when this
    /// returns, so it's moved right away.
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard let name = file.metadata?["fileName"] as? String else { return }
        WatchPhotos.store(file.fileURL, named: name)
        Task { @MainActor in WatchPhotos.shared.didChange() }
    }
}

/// The parents' photos, saved on the watch with the same file names as on the iPhone.
@Observable
final class WatchPhotos {
    static let shared = WatchPhotos()

    /// Changes when a photo arrives, so icons already on screen redraw with it.
    private(set) var version = 0

    nonisolated static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "Photos", directoryHint: .isDirectory)
    }

    func didChange() {
        version += 1
    }

    /// The photo, or `nil` when it hasn't arrived from the iPhone yet.
    func image(named fileName: String) -> UIImage? {
        _ = version
        let url = Self.directory.appending(path: (fileName as NSString).lastPathComponent)
        return UIImage(contentsOfFile: url.path(percentEncoded: false))
    }

    nonisolated static func exists(_ fileName: String) -> Bool {
        let url = directory.appending(path: (fileName as NSString).lastPathComponent)
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    nonisolated static func store(_ source: URL, named fileName: String) {
        // Only the file name, never a path, so a photo can't land anywhere else.
        let destination = directory.appending(path: (fileName as NSString).lastPathComponent)
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        try? fileManager.removeItem(at: destination)
        try? fileManager.moveItem(at: source, to: destination)
    }
}
