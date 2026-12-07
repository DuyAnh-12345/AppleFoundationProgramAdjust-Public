//
//  TestAccountStore.swift
//  AppleFoundationProgramAdjust
//
//  Keeps track of who is signed in. Started as a list of built-in demo
//  accounts (handy for testing without a network) and now also fronts
//  real Firebase sign in / sign up — successful Firebase logins are
//  mirrored into the same account list the rest of the app reads. Also
//  owns the score bookkeeping (points for creating groups, updating
//  interests, and finishing weekly tasks).
//

import Combine
import FirebaseAuth
import Foundation

struct TestAccount: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var email: String
    var memberSince: String
    var interests: [String]
    var score: Int
    var groupsCreated: Int
    var interestUpdates: Int
    var hasSeenHomeTour: Bool = false
    var hasSeenChatTour: Bool = false
    var hasSeenScoreTour: Bool = false
    var hasSeenProfileTour: Bool = false
    var hasSeenCreateGroupTour: Bool = false
    var completedTaskPrompts: Set<String> = []
    var firebaseUID: String?
}

extension TestAccount {
    static let defaultAccounts: [TestAccount] = [
        TestAccount(
            id: UUID(),
            name: "Guest",
            email: "",
            memberSince: "",
            interests: [],
            score: 0,
            groupsCreated: 0,
            interestUpdates: 0
        )
    ]
}

@MainActor
final class TestAccountStore: ObservableObject {
    @Published private(set) var accounts: [TestAccount]
    @Published var currentAccountID: UUID
    @Published var isAuthenticating = false
    @Published var authError: String?

    private let firebase = FirebaseService.shared

    private static let emailFormatPattern = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#

    init(accounts: [TestAccount]? = nil) {
        let seedAccounts = accounts ?? TestAccount.defaultAccounts
        self.accounts = seedAccounts
        self.currentAccountID = seedAccounts.first?.id ?? UUID()
    }

    var currentAccount: TestAccount {
        accounts.first(where: { $0.id == currentAccountID }) ?? accounts[0]
    }

    func switchAccount(to id: UUID) {
        guard accounts.contains(where: { $0.id == id }) else { return }
        currentAccountID = id
    }

    // MARK: - Firebase Auth Login


    func logInWithFirebase(email: String, password: String) async -> Bool {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        isAuthenticating = true
        authError = nil

        do {
            let user = try await firebase.logIn(email: normalizedEmail, password: normalizedPassword)

            if let index = accounts.firstIndex(where: { $0.email.lowercased() == normalizedEmail }) {
                accounts[index].firebaseUID = user.uid
                currentAccountID = accounts[index].id
            } else {
                if let profile = try? await firebase.fetchUserProfile(uid: user.uid) {
                    let account = TestAccount(
                        id: UUID(),
                        name: profile.name,
                        email: profile.email,
                        memberSince: profile.memberSince,
                        interests: profile.interests,
                        score: profile.score,
                        groupsCreated: profile.groupsCreated,
                        interestUpdates: profile.interestUpdates,
                        hasSeenHomeTour: profile.hasSeenHomeTour,
                        hasSeenChatTour: profile.hasSeenChatTour,
                        hasSeenScoreTour: profile.hasSeenScoreTour,
                        hasSeenProfileTour: profile.hasSeenProfileTour,
                        hasSeenCreateGroupTour: profile.hasSeenCreateGroupTour,
                        completedTaskPrompts: Set(profile.completedTaskPrompts),
                        firebaseUID: user.uid
                    )
                    accounts.append(account)
                    currentAccountID = account.id
                } else {
                    let account = TestAccount(
                        id: UUID(),
                        name: user.email ?? normalizedEmail,
                        email: normalizedEmail,
                        memberSince: currentMonthYear(),
                        interests: [],
                        score: 0,
                        groupsCreated: 0,
                        interestUpdates: 0,
                        firebaseUID: user.uid
                    )
                    accounts.append(account)
                    currentAccountID = account.id
                }
            }

            isAuthenticating = false
            return true
        } catch {
            authError = firebaseErrorMessage(error)
            isAuthenticating = false
            return false
        }
    }

    // MARK: - Firebase Auth Sign Up


    func signUpWithFirebase(name: String, email: String, password: String) async -> Result<Void, SignUpError> {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else { return .failure(.missingName) }
        guard !normalizedEmail.isEmpty else { return .failure(.missingEmail) }
        guard normalizedEmail.range(of: Self.emailFormatPattern, options: .regularExpression) != nil else {
            return .failure(.invalidEmailFormat)
        }
        guard !normalizedPassword.isEmpty else { return .failure(.missingPassword) }

        isAuthenticating = true
        authError = nil

        do {
            let user = try await firebase.signUp(email: normalizedEmail, password: normalizedPassword)

            let profile = UserProfile(
                uid: user.uid,
                name: trimmedName,
                email: normalizedEmail,
                memberSince: currentMonthYear()
            )
            try await firebase.saveUserProfile(profile)

            let newAccount = TestAccount(
                id: UUID(),
                name: trimmedName,
                email: normalizedEmail,
                memberSince: currentMonthYear(),
                interests: [],
                score: 0,
                groupsCreated: 0,
                interestUpdates: 0,
                firebaseUID: user.uid
            )
            accounts.append(newAccount)
            currentAccountID = newAccount.id

            isAuthenticating = false
            return .success(())
        } catch {
            isAuthenticating = false
            let nsError = error as NSError
            if nsError.domain == AuthErrorDomain,
               nsError.code == AuthErrorCode.Code.emailAlreadyInUse.rawValue {
                return .failure(.emailAlreadyExists)
            }
            authError = firebaseErrorMessage(error)
            return .failure(.firebaseError(firebaseErrorMessage(error)))
        }
    }

    // MARK: - Sync to Firebase

    func syncCurrentAccountToFirebase() async {
        let account = currentAccount
        guard let uid = account.firebaseUID ?? firebase.currentUID else { return }

        var profile = UserProfile(
            uid: uid,
            name: account.name,
            email: account.email,
            memberSince: account.memberSince,
            interests: account.interests,
            score: account.score,
            groupsCreated: account.groupsCreated,
            interestUpdates: account.interestUpdates
        )
        profile.hasSeenHomeTour = account.hasSeenHomeTour
        profile.hasSeenChatTour = account.hasSeenChatTour
        profile.hasSeenScoreTour = account.hasSeenScoreTour
        profile.hasSeenProfileTour = account.hasSeenProfileTour
        profile.hasSeenCreateGroupTour = account.hasSeenCreateGroupTour
        profile.completedTaskPrompts = Array(account.completedTaskPrompts)
        try? await firebase.saveUserProfile(profile)
    }

    func signOutFirebase() {
        try? firebase.signOut()
    }

    // MARK: - Existing mutations (unchanged API)

    func syncCurrentInterests(_ interests: [String]) {
        updateCurrentAccount { account in
            account.interests = interests
        }
        Task { await syncCurrentAccountToFirebase() }
    }

    func recordInterestUpdate(_ interests: [String]) {
        updateCurrentAccount { account in
            account.interests = interests
            account.interestUpdates += 1
            account.score += 5
        }
        Task { await syncCurrentAccountToFirebase() }
    }

    func recordGroupCreated() {
        updateCurrentAccount { account in
            account.groupsCreated += 1
            account.score += 10
        }
        Task { await syncCurrentAccountToFirebase() }
    }

    func markTaskCompleted(prompt: String) {
        updateCurrentAccount { account in
            if account.completedTaskPrompts.insert(prompt).inserted {
                account.score += 5
            }
        }
        Task { await syncCurrentAccountToFirebase() }
    }

    func markHomeTourSeen() {
        updateCurrentAccount { $0.hasSeenHomeTour = true }
        Task { await syncCurrentAccountToFirebase() }
    }

    func markChatTourSeen() {
        updateCurrentAccount { $0.hasSeenChatTour = true }
        Task { await syncCurrentAccountToFirebase() }
    }

    func markScoreTourSeen() {
        updateCurrentAccount { $0.hasSeenScoreTour = true }
        Task { await syncCurrentAccountToFirebase() }
    }

    func markProfileTourSeen() {
        updateCurrentAccount { $0.hasSeenProfileTour = true }
        Task { await syncCurrentAccountToFirebase() }
    }

    func markCreateGroupTourSeen() {
        updateCurrentAccount { $0.hasSeenCreateGroupTour = true }
        Task { await syncCurrentAccountToFirebase() }
    }

    func resetTutorialFlags() {
        updateCurrentAccount { account in
            account.hasSeenHomeTour = false
            account.hasSeenChatTour = false
            account.hasSeenScoreTour = false
            account.hasSeenProfileTour = false
            account.hasSeenCreateGroupTour = false
        }
        Task { await syncCurrentAccountToFirebase() }
    }

    private func updateCurrentAccount(_ mutation: (inout TestAccount) -> Void) {
        guard let index = accounts.firstIndex(where: { $0.id == currentAccountID }) else { return }
        mutation(&accounts[index])
    }

    private func currentMonthYear() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: Date())
    }

    private func firebaseErrorMessage(_ error: Error) -> String {
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain else {
            return error.localizedDescription
        }
        let code = AuthErrorCode.Code(rawValue: nsError.code)
        switch code {
        case .wrongPassword, .invalidCredential:
            return "Email or password is incorrect."
        case .userNotFound:
            return "No account found with that email."
        case .emailAlreadyInUse:
            return "That email is already registered."
        case .weakPassword:
            return "Password must be at least 6 characters."
        case .invalidEmail:
            return "Enter a valid email address."
        case .networkError:
            return "Network error. Check your connection."
        default:
            return error.localizedDescription
        }
    }
}

extension TestAccountStore {
    enum SignUpError: LocalizedError {
        case missingName
        case missingEmail
        case invalidEmailFormat
        case missingPassword
        case emailAlreadyExists
        case firebaseError(String)

        var errorDescription: String? {
            switch self {
            case .missingName:
                return "Enter your name to create an account."
            case .missingEmail:
                return "Enter an email address to create an account."
            case .invalidEmailFormat:
                return "Enter a valid email address."
            case .missingPassword:
                return "Enter a password to create an account."
            case .emailAlreadyExists:
                return "That email is already used by another account."
            case .firebaseError(let message):
                return message
            }
        }
    }
}
