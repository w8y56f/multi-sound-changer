import AppKit
import Sparkle
import SwiftUI

@MainActor
final class AppUpdates: ObservableObject {
    static let shared = AppUpdates()
    @Published private(set) var automaticallyChecks = true
    @Published private(set) var isAvailable = false

    private let driver: UpdateUserDriver
    private let updater: SPUUpdater
    private var startupError: Error?

    private init() {
        let driver = UpdateUserDriver(hostBundle: .main, delegate: nil)
        self.driver = driver
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: nil)
        // Sparkle owns the preference and its scheduling, including the last check date.
        automaticallyChecks = updater.automaticallyChecksForUpdates
    }

    func start() {
        do {
            try updater.start()
            isAvailable = true
        } catch {
            startupError = error
        }
    }

    func setAutomaticallyChecks(_ enabled: Bool) {
        updater.automaticallyChecksForUpdates = enabled
        automaticallyChecks = updater.automaticallyChecksForUpdates
    }

    func check() {
        if let startupError {
            let alert = NSAlert()
            alert.messageText = AppPreferences.shared.text("Could Not Check for Updates")
            alert.informativeText = startupError.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        } else {
            updater.checkForUpdates()
        }
    }
}

@MainActor
private final class UpdateUserDriver: SPUStandardUserDriver {
    private var offer: NSPanel?

    override func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState,
                                  reply: @escaping (SPUUserUpdateChoice) -> Void) {
        // Let Sparkle handle informational releases and updates that are already staged.
        guard state.stage == .notDownloaded, !appcastItem.isInformationOnlyUpdate else {
            super.showUpdateFound(with: appcastItem, state: state, reply: reply)
            return
        }
        super.dismissUpdateInstallation()
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 460, height: 310),
                            styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = AppPreferences.shared.text("Version %@ Is Available", appcastItem.displayVersionString)
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: UpdateOffer(
            notes: appcastItem.itemDescription,
            finish: { [weak self] choice, stopAutomaticChecks in
                if stopAutomaticChecks {
                    AppUpdates.shared.setAutomaticallyChecks(false)
                }
                self?.closeOffer()
                reply(choice)
            }
        ))
        offer = panel
        panel.center()
        showUpdateInFocus()
    }

    override func showUpdateInFocus() {
        if let offer {
            NSApp.activate(ignoringOtherApps: true)
            offer.makeKeyAndOrderFront(nil)
        } else {
            super.showUpdateInFocus()
        }
    }

    override func dismissUpdateInstallation() {
        closeOffer()
        super.dismissUpdateInstallation()
    }

    private func closeOffer() {
        offer?.close()
        offer = nil
    }
}

private struct UpdateOffer: View {
    @ObservedObject private var preferences = AppPreferences.shared
    @ObservedObject private var updates = AppUpdates.shared
    @State private var stopAutomaticChecks = false
    let notes: String?
    let finish: (SPUUserUpdateChoice, Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView {
                Text(notes ?? preferences.text("No release notes were provided."))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Toggle(preferences.text("Stop Checking for Updates Automatically"), isOn: Binding(
                get: { stopAutomaticChecks || !updates.automaticallyChecks },
                set: { stopAutomaticChecks = $0 }
            ))
            .disabled(!updates.automaticallyChecks)
            Text(preferences.text("You can turn automatic update checks back on in About."))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button(preferences.text("Skip This Version")) { finish(.skip, stopAutomaticChecks) }
                Spacer()
                Button(preferences.text("Later")) { finish(.dismiss, stopAutomaticChecks) }
                    .keyboardShortcut(.cancelAction)
                Button(preferences.text("Install Update")) { finish(.install, stopAutomaticChecks) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460, height: 310)
    }
}
