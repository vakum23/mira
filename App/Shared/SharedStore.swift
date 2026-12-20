import Foundation
import SwiftData
import CoreData
import WidgetKit
#if canImport(UserNotifications)
import UserNotifications
#endif
import MiraCore
import MiraModel
import MiraDomain

/// The one store, shared by the app, its widgets, its intents and the Watch's complications.
///
/// Only the app (on the Watch, the Watch app) opens it with iCloud and migrates it. Widgets,
/// intents run by a widget, and complications open the App Group's file with iCloud off, and
/// only when it is already at the current version (`MiraStoreFactory.openWithoutMigrating`).
/// Without an App Group, or before the app has made the store, they show "Open Mira once to
/// finish setting up" and never write: nothing goes into a store the app can't see.
enum SharedStore {
    static func setting(_ key: String) -> String? {
        guard let v = Bundle.main.object(forInfoDictionaryKey: key) as? String, !v.isEmpty, !v.hasPrefix("$(") else { return nil }
        return v
    }

    static var options: StoreOptions {
        StoreOptions(appGroup: setting("MiraAppGroup"), cloudKitContainer: setting("MiraCloudKitContainer"))
    }

    /// A widget, complication or the intents running inside one.
    static let isExtension = Bundle.main.bundlePath.hasSuffix(".appex")

    /// What a widget shows, and an intent says, when there is no store it may use yet.
    static let notReadyLine = "Open Mira once to finish setting up."

    /// How the store opened. The app keeps an unreadable store aside and starts fresh; a widget,
    /// intent or complication never moves, makes or migrates the file, and has an empty store in
    /// memory to draw its placeholder from instead. Never a crash (audit item 2, Dec 18).
    @MainActor
    static let opening: StoreOpening = {
        if !isExtension { return MiraStoreFactory.openOrRecover(options) }
        if let c = MiraStoreFactory.openWithoutMigrating(options).container { return StoreOpening(container: c, problem: nil) }
        return MiraStoreFactory.openOrRecover(StoreOptions.preview)
    }()

    /// Whether the store is the real one, so widgets can show it and intents can write to it.
    /// False in an extension that found no shared store, and wherever only memory opened.
    @MainActor
    static var isReady: Bool {
        if opening.problem == .memoryOnly { return false }
        return !isExtension || !opening.container.configurations.contains { $0.isStoredInMemoryOnly }
    }

    @MainActor
    static var container: ModelContainer { opening.container }

    @MainActor
    static var commands: Commands { Commands(context: container.mainContext) }

    /// The commands an intent writes with, or an honest "open Mira" when there is no store it
    /// may write to. Never "Logged" or "Added" for a change that went nowhere.
    @MainActor
    static func writer() throws -> Commands {
        guard isReady else { throw NotSetUp() }
        return commands
    }

    /// After an intent's change: make sure it saved (a failed save says so instead of a
    /// success), reload the widgets, and have the app refresh and plan its nudges again. In a
    /// widget's process, where the app's planner doesn't run, the nudges about what was just
    /// done are taken back here, so "time for Spanish" doesn't arrive after she logged it.
    @MainActor
    static func didWrite(_ commands: Commands, about subjects: [String] = []) throws {
        if commands.context.hasChanges { try commands.context.save() }
        WidgetCenter.shared.reloadAllTimelines()
        StoreChanges.post()
        #if os(iOS)
        if isExtension && !subjects.isEmpty { withdrawNudges(about: Set(subjects)) }
        #endif
    }

    #if os(iOS)
    private static func withdrawNudges(about subjects: Set<String>) {
        Task {
            let center = UNUserNotificationCenter.current()
            let ids = await center.pendingNotificationRequests()
                .filter { ($0.content.userInfo["subject"] as? String).map(subjects.contains) ?? false }
                .map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
    #endif
}

/// The intent's answer when the shared store isn't there: Siri says it, and nothing is written.
struct NotSetUp: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "Open Mira once to finish setting up." }
}

/// One "the store changed" path between processes. A widget or an intent posts it after a
/// write; the app and the Watch app listen, along with the store's own remote-change and
/// iCloud import notifications, and refresh what they show.
enum StoreChanges {
    static let darwinName = "app.mira.storeChanged"
    static let notification = Notification.Name("MiraStoreChanged")

    /// Tells this process and any other Mira process that the store changed.
    static func post() {
        NotificationCenter.default.post(name: notification, object: nil)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(darwinName as CFString), nil, nil, true)
    }

    /// Calls `changed` on the main actor whenever the store changes outside this view of it:
    /// another process wrote (a widget button, Siri), or iCloud brought something in.
    /// Keep the returned token for as long as you listen.
    @MainActor
    static func observe(_ changed: @escaping @MainActor () -> Void) -> Listener {
        Listener(changed)
    }

    @MainActor
    final class Listener {
        nonisolated(unsafe) private var tokens: [NSObjectProtocol] = []
        private let changed: @MainActor () -> Void
        private var pending = false

        init(_ changed: @escaping @MainActor () -> Void) {
            self.changed = changed
            for name in [StoreChanges.notification, .NSPersistentStoreRemoteChange] {
                tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.schedule() }
                })
            }
            // iCloud brought changes in (from the phone, the Mac, the Watch): once an import ends.
            tokens.append(NotificationCenter.default.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification,
                                                                 object: nil, queue: .main) { [weak self] note in
                let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] as? NSPersistentCloudKitContainer.Event
                guard let event, event.type == .import, event.endDate != nil else { return }
                MainActor.assumeIsolated { self?.schedule() }
            })
            let observer = Unmanaged.passUnretained(self).toOpaque()
            CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), observer, { _, observer, _, _, _ in
                guard let observer else { return }
                let listener = Unmanaged<Listener>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in listener.schedule() }
            }, StoreChanges.darwinName as CFString, nil, .deliverImmediately)
        }

        /// Many notifications arrive together (an import is several); refresh once for them.
        private func schedule() {
            guard !pending else { return }
            pending = true
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(300))
                guard let self else { return }
                self.pending = false
                self.changed()
            }
        }

        deinit {
            for t in tokens { NotificationCenter.default.removeObserver(t) }
            CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque())
        }
    }
}
