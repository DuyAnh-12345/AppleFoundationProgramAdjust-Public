//
//  TutorialManager.swift
//  AppleFoundationProgramAdjust
//

import Combine
import SwiftUI

struct TutorialStep {
    let title: String
    let bodyText: String
    let position: TutorialPosition
}

enum TutorialPosition {
    case top, center, bottom
}

/// Coordinates the interactive spotlight tours (Home, Chat, Score). Whether
/// a tour has already been seen lives on the signed-in TestAccount itself
/// (see TestAccountStore), not in UserDefaults — so a brand-new sign-up
/// always gets the full tour, regardless of what other accounts on this
/// device have already seen or skipped.
final class TutorialManager: ObservableObject {
    @Published var homeTourStep: Int? = nil
    @Published var chatTourStep: Int? = nil
    @Published var scoreTourStep: Int? = nil
    @Published var profileTourStep: Int? = nil
    @Published var createGroupTourStep: Int? = nil
    @Published var showWelcomePopup = false
    @Published var shouldSwitchToChats = false
    @Published var shouldSwitchToScore = false

    func triggerWelcome(hasSeenHomeTour: Bool) {
        if !hasSeenHomeTour && homeTourStep == nil { showWelcomePopup = true }
    }

    func startHomeTour() {
        showWelcomePopup = false
        homeTourStep = 0
    }

    func skipWelcome(_ accountStore: TestAccountStore) {
        showWelcomePopup = false
        accountStore.markHomeTourSeen()
        accountStore.markChatTourSeen()
        accountStore.markScoreTourSeen()
        accountStore.markProfileTourSeen()
        accountStore.markCreateGroupTourSeen()
    }

    func advanceHomeTour(totalSteps: Int, accountStore: TestAccountStore) {
        guard let step = homeTourStep else { return }
        if step + 1 < totalSteps {
            homeTourStep = step + 1
        } else {
            homeTourStep = nil
            accountStore.markHomeTourSeen()
            shouldSwitchToChats = true
        }
    }

    /// Steps back to re-read a previous tooltip. No-op on the first step —
    /// the tour doesn't reach back into the Welcome popup or a prior tour.
    func retreatHomeTour() {
        guard let step = homeTourStep, step > 0 else { return }
        homeTourStep = step - 1
    }

    func startChatTour(hasSeenChatTour: Bool) {
        if !hasSeenChatTour { chatTourStep = 0 }
    }

    func advanceChatTour(totalSteps: Int, accountStore: TestAccountStore) {
        guard let step = chatTourStep else { return }
        if step + 1 < totalSteps {
            chatTourStep = step + 1
        } else {
            chatTourStep = nil
            accountStore.markChatTourSeen()
            shouldSwitchToScore = true
        }
    }

    func retreatChatTour() {
        guard let step = chatTourStep, step > 0 else { return }
        chatTourStep = step - 1
    }

    func startScoreTour(hasSeenScoreTour: Bool) {
        if !hasSeenScoreTour { scoreTourStep = 0 }
    }

    func advanceScoreTour(totalSteps: Int, accountStore: TestAccountStore) {
        guard let step = scoreTourStep else { return }
        if step + 1 < totalSteps {
            scoreTourStep = step + 1
        } else {
            scoreTourStep = nil
            accountStore.markScoreTourSeen()
        }
    }

    func retreatScoreTour() {
        guard let step = scoreTourStep, step > 0 else { return }
        scoreTourStep = step - 1
    }

    func startProfileTour(hasSeenProfileTour: Bool) {
        if !hasSeenProfileTour { profileTourStep = 0 }
    }

    func advanceProfileTour(totalSteps: Int, accountStore: TestAccountStore) {
        guard let step = profileTourStep else { return }
        if step + 1 < totalSteps {
            profileTourStep = step + 1
        } else {
            profileTourStep = nil
            accountStore.markProfileTourSeen()
        }
    }

    func retreatProfileTour() {
        guard let step = profileTourStep, step > 0 else { return }
        profileTourStep = step - 1
    }

    func startCreateGroupTour(hasSeenCreateGroupTour: Bool) {
        if !hasSeenCreateGroupTour { createGroupTourStep = 0 }
    }

    func advanceCreateGroupTour(totalSteps: Int, accountStore: TestAccountStore) {
        guard let step = createGroupTourStep else { return }
        if step + 1 < totalSteps {
            createGroupTourStep = step + 1
        } else {
            createGroupTourStep = nil
            accountStore.markCreateGroupTourSeen()
        }
    }

    func retreatCreateGroupTour() {
        guard let step = createGroupTourStep, step > 0 else { return }
        createGroupTourStep = step - 1
    }

    func resetAllTours(_ accountStore: TestAccountStore) {
        accountStore.resetTutorialFlags()
    }
}
