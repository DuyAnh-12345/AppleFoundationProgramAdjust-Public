//
//  AppleFoundationProgramAdjustApp.swift
//  AppleFoundationProgramAdjust
//
//  Created by Akash Bhatnagar on 16/7/2026.
//
//  The app's starting point. When the app launches, this opens the splash
//  screen and sets up the shared user settings (text size, extra contrast,
//  profile photo) so every screen can use them. The "extra contrast"
//  colour boost for the whole app is applied here too.
//

import FirebaseCore
import SwiftUI

@main
struct AppleFoundationProgramAdjustApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var accountStore = TestAccountStore()
    @StateObject private var tutorialManager = TutorialManager()
    @StateObject private var firebaseService = FirebaseService.shared

    init() {
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            LandingPage()
                .environmentObject(settings)
                .environmentObject(accountStore)
                .environmentObject(tutorialManager)
                .environmentObject(firebaseService)
                .contrast(settings.extraContrast ? 1.2 : 1.0)
        }
    }
}
