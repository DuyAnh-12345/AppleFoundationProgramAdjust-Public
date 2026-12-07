# Connect

An iOS app that helps people find their community — pick your interests, join (or create) local hobby groups, chat with your group, and complete weekly photo challenges together. Built in SwiftUI during the Apple Foundation Program, with a focus on accessibility: adjustable text size, an app-wide extra-contrast mode, and voice typing.

This public copy removes the team's Firebase configuration and sample login credentials. It starts with a clean Git history; the private team repository remains separate. Duy Anh Nguyen was the lead developer, working with the project team.

## Features

- **Interest-based groups** — pick 2–4 interests from ten categories and get matching group suggestions; search, join, create, and manage groups (with photos, invitations, and an owner role)
- **Group chat** — real-time messaging via Firebase, with edit/delete, voice messages (recorded with live speech-to-text transcription), and photo sharing
- **Weekly tasks** — shared and personal photo challenges per group, with a points/score system
- **Guided tutorials** — an overlay tour highlights each screen's controls on first visit
- **Accessibility** — 4-step text sizing, extra-contrast palette, and voice input, all synced to the user's account

## Tech

- **SwiftUI** for every screen
- **Firebase** Auth (accounts), Realtime Database (profiles, groups, chat — live observers keep devices in sync), and Storage (photos)
- Group join/leave runs inside Firebase transactions so concurrent taps can't corrupt member counts

## Project layout

```
Main/                          App entry point
AppleFoundationProgramAdjust/
  Model/                       Data + services (FirebaseService, AppSettings,
                               TestAccountStore, AudioRecorder, TutorialManager, ...)
  View/                        One file per screen (AuthView, HomeView,
                               ChatThreadView, ProfileView, ...)
  Assets.xcassets/             Icons and images
```

## Running it

1. Create your own Firebase project and enable Email/Password Authentication, Realtime Database, and Storage. Configure appropriate database and storage security rules for your project.
2. Register an iOS app with the bundle identifier configured in the Xcode target. Download its `GoogleService-Info.plist` and add it to the app target. This file is ignored by Git; do not use the team's original Firebase project.
3. Open `AppleFoundationProgramAdjust.xcodeproj` in Xcode and let Swift Package Manager resolve the Firebase packages.
4. Build for an iOS Simulator or device, then sign up with a new account. No demo accounts are included.
