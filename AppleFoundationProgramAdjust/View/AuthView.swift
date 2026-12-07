//
//  AuthView.swift
//  AppleFoundationProgramAdjust
//
//  The log in / sign up screen. A toggle switches between the two forms:
//  logging in (email + password) or creating an account (name, email,
//  password). Continuing leads to the interests page. The details typed
//  here are not yet checked against a real account system — this screen
//  is the visual flow only. A Back option returns to Get Started.
//

import SwiftUI

struct AuthView: View {
    var onBack: (() -> Void)? = nil

    private enum FocusedAuthField {
        case email
        case password
    }

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @StateObject private var emailHistory = EmailHistory()
    @FocusState private var focusedField: FocusedAuthField?
    @State private var showOnboarding = false
    @State private var showInterests = false
    @State private var showHome = false
    @State private var isLogin = true
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var authMessage: String?

    private var emailSuggestions: [String] {
        emailHistory.suggestions(for: email)
    }

    private var isValidEmailFormat: Bool {
        let pattern = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return email.range(of: pattern, options: .regularExpression) != nil
    }

    private var isDuplicateSignUpEmail: Bool {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return false }
        return accountStore.accounts.contains { $0.email.lowercased() == normalized }
    }

    private var signUpEmailError: String? {
        guard !isLogin, !email.isEmpty else { return nil }
        if !isValidEmailFormat {
            return "Enter a valid email address."
        }
        if isDuplicateSignUpEmail {
            return "This email is already registered."
        }
        return nil
    }

    private var canSubmit: Bool {
        guard !isLogin else { return true }
        return !name.trimmingCharacters(in: .whitespaces).isEmpty
            && !password.isEmpty
            && isValidEmailFormat
            && !isDuplicateSignUpEmail
    }

    var body: some View {
        ZStack {
            if showHome {
                HomeView(selectedInterests: accountStore.currentAccount.interests, onSignOut: handleSignOut)
                    .transition(.opacity)
            } else if showInterests {
                PickInterests(
                    onBack: { showInterests = false },
                    onSignOut: handleSignOut
                )
                    .transition(.opacity)
            } else if showOnboarding {
                OnboardingView(onContinue: {
                    showOnboarding = false
                    showInterests = true
                })
                .transition(.opacity)
            } else {
                authView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showHome)
        .animation(.easeInOut(duration: 0.3), value: showInterests)
        .animation(.easeInOut(duration: 0.3), value: showOnboarding)
    }

    private var authView: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 210, height: 210)
                .blur(radius: 10)
                .offset(x: 115, y: -280)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 95, height: 95)
                .blur(radius: 8)
                .offset(x: -175, y: -195)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.95 : 0.75))
                .frame(width: 150, height: 150)
                .blur(radius: 10)
                .offset(x: 55, y: 120)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.85 : 0.65))
                .frame(width: 235, height: 235)
                .blur(radius: 10)
                .offset(x: -135, y: 330)
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                Image("Connect")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .padding(.top, 24)

                Text(isLogin ? "Welcome Back" : "Create Account")
                    .font(.system(size: settings.scaled(38), weight: .semibold, design: .rounded))
                    .foregroundStyle(settings.primaryTextColor)
                    .padding(.top, 20)

                Text(isLogin ? "Log in to continue connecting." : "Sign up to start connecting.")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(settings.secondaryTextColor)
                    .padding(.top, 8)

                segmentedToggle
                    .padding(.top, 28)
                    .padding(.horizontal, 32)

                VStack(spacing: 16) {
                    if !isLogin {
                        authField("Name", text: $name)
                    }
                    VStack(spacing: 0) {
                        authField("Email", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .textContentType(.username)
                            .focused($focusedField, equals: .email)
                            .submitLabel(isLogin ? .go : .next)
                            .onSubmit {
                                if isLogin {
                                    submitAuth()
                                }
                            }

                        if isLogin && focusedField == .email && !emailSuggestions.isEmpty {
                            emailSuggestionList
                        }

                        if let signUpEmailError {
                            Text(signUpEmailError)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color(red: 0.78, green: 0.16, blue: 0.12))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)
                                .padding(.horizontal, 4)
                        }
                    }
                    authSecureField("Password", text: $password)
                        .focused($focusedField, equals: .password)
                        .submitLabel(isLogin ? .go : .done)
                        .onSubmit {
                            if isLogin {
                                submitAuth()
                            }
                        }
                }
                .padding(.top, 28)
                .padding(.horizontal, 32)

                if isLogin {
                    Button {
                    } label: {
                        Text("Forgot Password?")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(settings.accentColor)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 12)
                    .padding(.horizontal, 36)
                }

                Spacer()

                Button {
                    submitAuth()
                } label: {
                    Group {
                        if accountStore.isAuthenticating {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text(isLogin ? "Log In" : "Sign Up")
                        }
                    }
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(settings.accentColor.opacity(canSubmit && !accountStore.isAuthenticating ? 1 : 0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 4)
                }
                .disabled(!canSubmit || accountStore.isAuthenticating)
                .padding(.horizontal, 32)
                .padding(.bottom, 48)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isLogin)
        .alert("Sign In", isPresented: Binding(
            get: { authMessage != nil },
            set: { if !$0 { authMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(authMessage ?? "")
        }
        .overlay(alignment: .topLeading) {
            if let onBack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 19, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 19, weight: .semibold))
                    }
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 22)
                .padding(.top, 8)
            }
        }
    }

    private var segmentedToggle: some View {
        HStack(spacing: 0) {
            segmentButton("Log In", active: isLogin) { isLogin = true }
            segmentButton("Sign Up", active: !isLogin) { isLogin = false }
        }
        .padding(4)
        .background(settings.cardFillColor)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(settings.accentBorderColor, lineWidth: settings.borderLineWidth))
    }

    private func segmentButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(active ? .white : settings.secondaryTextColor)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(active ? settings.accentColor : Color.clear)
                .clipShape(Capsule())
        }
        .accessibilityLabel(title)
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }

    private func authField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(.system(size: 16))
            .padding(.horizontal, 18)
            .frame(height: 54)
            .background(settings.controlFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(settings.accentBorderColor, lineWidth: settings.borderLineWidth)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                if placeholder == "Email" {
                    focusedField = .email
                }
            }
    }

    private var emailSuggestionList: some View {
        VStack(spacing: 0) {
            ForEach(emailSuggestions, id: \.self) { suggestion in
                Button {
                    email = suggestion
                    focusedField = nil
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 14))
                            .foregroundStyle(settings.secondaryTextColor)
                        Text(suggestion)
                            .font(.system(size: 15))
                            .foregroundStyle(settings.primaryTextColor)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if suggestion != emailSuggestions.last {
                    Divider().padding(.leading, 44)
                }
            }
        }
        .background(settings.controlFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(settings.accentBorderColor, lineWidth: settings.borderLineWidth)
        )
        .padding(.top, 6)
    }

    private func authSecureField(_ placeholder: String, text: Binding<String>) -> some View {
        SecureField(placeholder, text: text)
            .font(.system(size: 16))
            .padding(.horizontal, 18)
            .frame(height: 54)
            .background(settings.controlFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(settings.accentBorderColor, lineWidth: settings.borderLineWidth)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                if placeholder == "Password" {
                    focusedField = .password
                }
            }
    }

    private func submitAuth() {
        Task {
            if isLogin {
                let success = await accountStore.logInWithFirebase(email: email, password: password)
                if success {
                    emailHistory.record(email)
                    if let uid = accountStore.currentAccount.firebaseUID {
                        settings.loadFromFirebase(uid: uid)
                        settings.startObserving(uid: uid)
                    }
                    if accountStore.currentAccount.interests.isEmpty {
                        showInterests = true
                    } else {
                        showHome = true
                    }
                } else {
                    authMessage = accountStore.authError ?? "Email or password is incorrect."
                }
                return
            }

            let result = await accountStore.signUpWithFirebase(name: name, email: email, password: password)
            switch result {
            case .success:
                emailHistory.record(email)
                if let uid = accountStore.currentAccount.firebaseUID {
                    settings.startObserving(uid: uid)
                }
                showOnboarding = true
            case .failure(let error):
                authMessage = error.localizedDescription
            }
        }
    }

    private func handleSignOut() {
        settings.stopObserving()
        accountStore.signOutFirebase()
        showHome = false
        showOnboarding = false
        showInterests = false
        isLogin = true
        name = ""
        email = ""
        password = ""
        authMessage = nil
    }
}

#Preview {
    AuthView()
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
        .environmentObject(TutorialManager())
}
