//
//  AppSettings.swift
//  AppleFoundationProgramAdjust
//
//  App-wide user preferences shared by every screen: text size, extra
//  contrast, profile photo, privacy and voice typing. Also defines the
//  app's colour palette — every colour has a normal and a high-contrast
//  version, so screens adapt automatically when Extra Contrast is on.
//  Changes are saved to Firebase so they follow the user across devices.
//

import Combine
import SwiftUI
import UIKit

final class AppSettings: ObservableObject {
    @Published var textSize = 2 {
        didSet { syncToFirebase() }
    }
    @Published var extraContrast = false {
        didSet { syncToFirebase() }
    }
    @Published var profileImage: UIImage?
    @Published var accountIsPrivate = true {
        didSet { syncToFirebase() }
    }
    @Published var voiceTypingEnabled = false {
        didSet { syncToFirebase() }
    }

    @Published var savedInterests: [String] {
        didSet {
            UserDefaults.standard.set(savedInterests, forKey: "savedInterests")
            syncToFirebase()
        }
    }

    // True while values are being applied FROM Firebase, so the didSet
    // observers above don't immediately write the same values back.
    private var isSyncing = false
    private var settingsObserverHandle: UInt?

    init() {
        self.savedInterests = UserDefaults.standard.stringArray(forKey: "savedInterests") ?? []
    }

    let minTextSize = 1
    let maxTextSize = 4

    var fontScale: CGFloat {
        switch textSize {
        case 1: 0.9
        case 3: 1.15
        case 4: 1.3
        default: 1.0
        }
    }

    func scaled(_ size: CGFloat) -> CGFloat {
        size * fontScale
    }

    func adaptiveColor(normal: Color, highContrast: Color) -> Color {
        extraContrast ? highContrast : normal
    }

    var backgroundGradient: [Color] {
        extraContrast
            ? [
                Color(red: 0.96, green: 0.93, blue: 0.86),
                Color.white,
                Color(red: 0.98, green: 0.89, blue: 0.81)
            ]
            : [
                Color(red: 0.98, green: 0.95, blue: 0.89),
                Color.white,
                Color(red: 0.99, green: 0.92, blue: 0.86)
            ]
    }

    var titleColor: Color {
        extraContrast ? .black : Color(red: 0.18, green: 0.35, blue: 0.25)
    }

    var primaryTextColor: Color {
        .black
    }

    var secondaryTextColor: Color {
        extraContrast ? .black : Color.black.opacity(0.55)
    }

    var accentColor: Color {
        extraContrast ? Color(red: 0.70, green: 0.24, blue: 0.08) : Color(red: 0.88, green: 0.36, blue: 0.17)
    }

    var accentBorderColor: Color {
        extraContrast ? .black : Color(red: 0.85, green: 0.44, blue: 0.28)
    }

    var darkGreenColor: Color {
        extraContrast ? .black : Color(red: 0.11, green: 0.29, blue: 0.19)
    }

    var terracottaColor: Color {
        extraContrast ? .black : Color(red: 0.62, green: 0.30, blue: 0.16)
    }
    
    var wordmarkGreen: Color {
        extraContrast ? .black : Color(red: 0.141, green: 0.318, blue: 0.227) // #24513A
    }

    var wordmarkOrange: Color {
        extraContrast ? .black : Color(red: 0.847, green: 0.353, blue: 0.188) // #D85A30
    }

    var wordmarkGradient: LinearGradient {
        LinearGradient(
            colors: extraContrast ? [.black, .black] : [wordmarkGreen, wordmarkOrange],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    var cardFillColor: Color {
        extraContrast ? .white : Color.white.opacity(0.85)
    }

    var controlFillColor: Color {
        extraContrast ? .white : Color.white
    }

    var mutedFillColor: Color {
        extraContrast ? Color(red: 0.94, green: 0.94, blue: 0.94) : Color(red: 0.97, green: 0.88, blue: 0.77)
    }

    var chipSelectedFill: Color {
        extraContrast ? Color(red: 0.98, green: 0.80, blue: 0.60) : Color(red: 0.97, green: 0.88, blue: 0.77)
    }

    var selectedFillColor: Color {
        extraContrast ? Color(red: 0.79, green: 0.87, blue: 0.73) : Color(red: 0.87, green: 0.93, blue: 0.83)
    }

    var selectedBorderColor: Color {
        extraContrast ? .black : Color(red: 0.42, green: 0.56, blue: 0.38)
    }

    var decorativeGreen: Color {
        extraContrast ? Color(red: 0.75, green: 0.83, blue: 0.66) : Color(red: 0.84, green: 0.90, blue: 0.78)
    }

    var decorativePeach: Color {
        extraContrast ? Color(red: 0.94, green: 0.72, blue: 0.62) : Color(red: 0.97, green: 0.81, blue: 0.73)
    }

    var borderLineWidth: CGFloat {
        extraContrast ? 2 : 1
    }

    // MARK: - Firebase sync

    func loadFromFirebase(uid: String) {
        Task { @MainActor in
            guard let data = try? await FirebaseService.shared.fetchUserSettings(uid: uid) else { return }
            isSyncing = true
            textSize = data.textSize
            extraContrast = data.extraContrast
            accountIsPrivate = data.accountIsPrivate
            voiceTypingEnabled = data.voiceTypingEnabled
            savedInterests = data.savedInterests
            isSyncing = false
        }
    }

    func startObserving(uid: String) {
        stopObserving()
        let db = FirebaseService.shared
        settingsObserverHandle = db.observeUserSettings(uid: uid) { [weak self] data in
            guard let self, let data else { return }
            Task { @MainActor in
                self.isSyncing = true
                self.textSize = data.textSize
                self.extraContrast = data.extraContrast
                self.accountIsPrivate = data.accountIsPrivate
                self.voiceTypingEnabled = data.voiceTypingEnabled
                self.savedInterests = data.savedInterests
                self.isSyncing = false
            }
        }
    }

    func stopObserving() {
        if let handle = settingsObserverHandle {
            settingsObserverHandle = nil
            let uid = FirebaseService.shared.currentUID ?? ""
            FirebaseService.shared.removeObserver(at: "settings/\(uid)", handle: handle)
        }
    }

    private func syncToFirebase() {
        guard !isSyncing else { return }
        guard let uid = FirebaseService.shared.currentUID else { return }
        let data = UserSettingsData(
            textSize: textSize,
            extraContrast: extraContrast,
            accountIsPrivate: accountIsPrivate,
            voiceTypingEnabled: voiceTypingEnabled,
            savedInterests: savedInterests
        )
        Task {
            try? await FirebaseService.shared.saveUserSettings(uid: uid, settings: data)
        }
    }
}
