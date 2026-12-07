//
//  EmailHistory.swift
//  AppleFoundationProgramAdjust
//
//  Remembers the email addresses that have successfully signed in on this
//  device, so the log-in screen can auto-complete them next time. The list
//  is saved on the device (it survives closing and reopening the app), keeps
//  the most recently used email first, and holds up to five addresses.
//

import Combine
import Foundation

final class EmailHistory: ObservableObject {
    @Published private(set) var emails: [String]

    private let storageKey = "loginEmailHistory"
    private let maxEmails = 5
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.emails = defaults.stringArray(forKey: storageKey) ?? []
    }

    /// Save an email after a successful sign in, moving it to the front.
    func record(_ email: String) {
        let cleaned = normalize(email)
        guard !cleaned.isEmpty else { return }

        var updated = emails.filter { $0 != cleaned }
        updated.insert(cleaned, at: 0)
        if updated.count > maxEmails {
            updated = Array(updated.prefix(maxEmails))
        }

        emails = updated
        defaults.set(updated, forKey: storageKey)
    }

    /// Remembered emails that match what the user has typed so far. When the
    /// field is empty, all remembered emails are offered.
    func suggestions(for input: String) -> [String] {
        let query = normalize(input)
        guard !query.isEmpty else { return emails }
        return emails.filter { $0.hasPrefix(query) && $0 != query }
    }

    private func normalize(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
