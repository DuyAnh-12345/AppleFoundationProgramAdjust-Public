//
//  ProfileView.swift
//  AppleFoundationProgramAdjust
//
//  The profile page. Shows the person's photo (tap the camera badge to
//  add, replace or remove it from the photo library), their name,
//  interests and joined groups, plus three sections: My Community
//  (change interests and see joined groups), Comfort &
//  Accessibility (working text-size and extra-contrast controls, and
//  voice typing / gentle reminder switches), and Help & Account
//  (help entries and sign out — visual only for now).
//

import PhotosUI
import SwiftUI

struct ProfileView: View {
    var interests: [String] = ["Gardening", "Travel", "Cooking", "Music"]
    var joinedGroups: [GroupItem] = []
    var onBack: () -> Void
    var onInterestsChanged: ([String]) -> Void = { _ in }
    var onSignOut: (() -> Void)? = nil
    var onTourFinished: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var showChangeInterests = false
    @State private var showMyGroups = false
    @State private var showSupportSheet = false
    @State private var showHowConnectWorks = false
    @State private var showPrivacySheet = false
    @State private var showEmergencyContactEditor = false
    @State private var showPhotoOptions = false
    @State private var showPhotoPicker = false
    @State private var photoSelection: PhotosPickerItem?
    @State private var emergencyContactName = "Alex Bennett"
    @State private var emergencyContactRelationship = "Brother"
    @State private var emergencyContactPhone = "0412 555 010"
    @State private var communityCardFrame: CGRect = .zero
    @State private var comfortCardFrame: CGRect = .zero
    @State private var helpCardFrame: CGRect = .zero

    private let profileTourSteps: [TutorialStep] = [
        TutorialStep(
            title: "My Community",
            bodyText: "Change your interests and see the groups you've joined.",
            position: .center
        ),
        TutorialStep(
            title: "Comfort & Accessibility",
            bodyText: "Adjust text size, turn on voice typing, boost contrast, or get a gentle reminder if a task is waiting.",
            position: .center
        ),
        TutorialStep(
            title: "Help & Account",
            bodyText: "Reach a real person, replay this tour anytime, review your privacy settings, or sign out.",
            position: .center
        ),
    ]

    private let chipGreenFill = Color(red: 0.87, green: 0.93, blue: 0.83)
    private let chipGreenBorder = Color(red: 0.42, green: 0.56, blue: 0.38)
    private let iconGreenBG = Color(red: 0.85, green: 0.91, blue: 0.80)
    private let iconAmberBG = Color(red: 0.97, green: 0.89, blue: 0.72)
    private let iconPinkBG = Color(red: 1.0, green: 0.86, blue: 0.80)
    private let signOutRed = Color(red: 0.78, green: 0.16, blue: 0.12)

    private var privacySubtitle: String {
        settings.accountIsPrivate ? "Private account" : "Public account"
    }

    private var interestsList: String {
        interests.joined(separator: ", ")
    }

    private var currentAccount: TestAccount {
        accountStore.currentAccount
    }

    private var groupsList: String {
        joinedGroups.isEmpty
            ? "You haven't joined any groups yet"
            : joinedGroups.map(\.name).joined(separator: ", ")
    }

    var body: some View {
        ZStack {
            if showChangeInterests {
                PickInterests(
                    title: "Change your interests",
                    initialSelection: interests,
                    onConfirm: { names in
                        accountStore.recordInterestUpdate(names)
                        onInterestsChanged(names)
                        showChangeInterests = false
                    },
                    onBack: { showChangeInterests = false }
                )
                .transition(.opacity)
            } else if showMyGroups {
                MyGroupsView(groups: joinedGroups, onBack: { showMyGroups = false })
                    .transition(.opacity)
            } else {
                profileContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showChangeInterests)
        .animation(.easeInOut(duration: 0.25), value: showMyGroups)
        .confirmationDialog("Profile photo", isPresented: $showPhotoOptions, titleVisibility: .visible) {
            Button(settings.profileImage == nil ? "Add photo" : "Replace photo") {
                showPhotoPicker = true
            }
            if settings.profileImage != nil {
                Button("Remove photo", role: .destructive) {
                    settings.profileImage = nil
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoSelection, matching: .images)
        .onChange(of: photoSelection) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    settings.profileImage = image
                }
                photoSelection = nil
            }
        }
        .sheet(isPresented: $showSupportSheet) {
            supportSheet
                .presentationDetents([.fraction(0.5), .medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showHowConnectWorks) {
            howConnectWorksSheet
                .presentationDetents([.fraction(0.5), .medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showPrivacySheet) {
            privacySheet
                .presentationDetents([.fraction(0.42)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showEmergencyContactEditor) {
            emergencyContactEditor
                .presentationDetents([.fraction(0.42)])
                .presentationDragIndicator(.visible)
        }
    }

    private var profileContent: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            avatarSection
                                .padding(.top, 16)

                            VStack(spacing: 0) {
                                sectionHeader("My Community")

                                card {
                                    navRow(
                                        icon: "heart", iconBG: iconGreenBG,
                                        title: "Modify my interests",
                                        subtitle: "\(interestsList) · changes your suggested groups",
                                        action: { showChangeInterests = true }
                                    )
                                    divider
                                    navRow(
                                        icon: "person.2", iconBG: iconGreenBG,
                                        title: "My groups",
                                        subtitle: groupsList,
                                        action: { showMyGroups = true }
                                    )
                                }
                            }
                            .captureFrame(to: $communityCardFrame)
                            .padding(.top, 30)
                            .id("profileCommunity")

                            VStack(spacing: 0) {
                                sectionHeader("Comfort & Accessibility")

                                card {
                                    textSizeRow
                                    divider
                                    toggleRow(
                                        icon: "mic", iconBG: iconGreenBG,
                                        title: "Voice typing",
                                        subtitle: "Speak instead of typing, everywhere",
                                        isOn: $settings.voiceTypingEnabled
                                    )
                                    divider
                                    toggleRow(
                                        icon: "sun.max", iconBG: iconAmberBG,
                                        title: "Extra contrast",
                                        subtitle: "Stronger colours and outlines",
                                        isOn: $settings.extraContrast
                                    )
                                }
                            }
                            .captureFrame(to: $comfortCardFrame)
                            .padding(.top, 28)
                            .id("profileComfort")

                            VStack(spacing: 0) {
                                sectionHeader("Help & Account")

                                card {
                                    navRow(
                                        icon: "phone", iconBG: iconPinkBG,
                                        title: "Talk to a person",
                                        subtitle: "Free phone help and emergency details",
                                        action: { showSupportSheet = true }
                                    )
                                    divider
                                    navRow(
                                        icon: "book", iconBG: iconGreenBG,
                                        title: "How Connect works",
                                        subtitle: "A simple picture guide",
                                        action: { showHowConnectWorks = true }
                                    )
                                    divider
                                    navRow(
                                        icon: "arrow.counterclockwise", iconBG: iconGreenBG,
                                        title: "Redo the tutorial",
                                        subtitle: "Walk through the app tour again",
                                        action: {
                                            tutorial.resetAllTours(accountStore)
                                            onBack()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                tutorial.triggerWelcome(hasSeenHomeTour: accountStore.currentAccount.hasSeenHomeTour)
                                            }
                                        }
                                    )
                                    divider
                                    navRow(
                                        icon: "checkmark.shield", iconBG: iconGreenBG,
                                        title: "Privacy",
                                        subtitle: privacySubtitle,
                                        action: { showPrivacySheet = true }
                                    )
                                    divider
                                    signOutRow
                                }
                            }
                            .captureFrame(to: $helpCardFrame)
                            .padding(.top, 28)
                            .id("profileHelp")

                            Text("Connect · version 1.0")
                                .font(.system(size: settings.scaled(14)))
                                .foregroundStyle(settings.secondaryTextColor)
                                .padding(.top, 24)
                                .padding(.bottom, 40)
                        }
                        .padding(.horizontal, 22)
                    }
                    .onChange(of: tutorial.profileTourStep) { oldStep, newStep in
                        guard let newStep else { return }
                        let anchorID: String
                        switch newStep {
                        case 0: anchorID = "profileCommunity"
                        case 1: anchorID = "profileComfort"
                        case 2: anchorID = "profileHelp"
                        default: return
                        }
                        let delay: Double = oldStep == nil ? 0.15 : 0.0
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                proxy.scrollTo(anchorID, anchor: .top)
                            }
                        }
                    }
                }
            }

            if let step = tutorial.profileTourStep, step < profileTourSteps.count {
                let tourStep = profileTourSteps[step]
                let frame: CGRect = {
                    switch step {
                    case 0: return communityCardFrame
                    case 1: return comfortCardFrame
                    case 2: return helpCardFrame
                    default: return .zero
                    }
                }()
                SpotlightOverlay(
                    spotlightFrame: frame,
                    step: step,
                    totalSteps: profileTourSteps.count,
                    title: tourStep.title,
                    bodyText: tourStep.bodyText,
                    tooltipBelow: true,
                    onNext: {
                        let wasLastStep = step + 1 >= profileTourSteps.count
                        tutorial.advanceProfileTour(totalSteps: profileTourSteps.count, accountStore: accountStore)
                        if wasLastStep {
                            onTourFinished?()
                        }
                    },
                    onBack: {
                        tutorial.retreatProfileTour()
                    }
                )
            }
        }
        .onAppear { tutorial.startProfileTour(hasSeenProfileTour: accountStore.currentAccount.hasSeenProfileTour) }
        .animation(.easeInOut(duration: 0.3), value: tutorial.profileTourStep)
    }

    private var topBar: some View {
        ZStack {
            Text("Profile")
                .font(.system(size: settings.scaled(26), weight: .semibold, design: .serif))
                .foregroundStyle(settings.titleColor)

            HStack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: settings.scaled(19), weight: .semibold))
                        Text("Back")
                            .font(.system(size: settings.scaled(19), weight: .semibold))
                    }
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.horizontal, 22)
        }
        .padding(.vertical, 10)
    }

    private var avatarSection: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let photo = settings.profileImage {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Circle()
                            .fill(settings.darkGreenColor)
                            .overlay(
                                Text("O")
                                    .font(.system(size: settings.scaled(52), weight: .semibold, design: .serif))
                                    .foregroundStyle(.white)
                            )
                    }
                }
                .frame(width: 110, height: 110)
                .clipShape(Circle())

                Button {
                    showPhotoOptions = true
                } label: {
                    Circle()
                        .fill(settings.accentColor)
                        .frame(width: 36, height: 36)
                        .overlay(
                            Image(systemName: "camera.fill")
                                .font(.system(size: settings.scaled(15)))
                                .foregroundStyle(.white)
                        )
                        .overlay(
                            Circle().stroke(Color(red: 0.98, green: 0.95, blue: 0.89), lineWidth: 3)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(settings.profileImage == nil ? "Add profile photo" : "Change profile photo")
                .offset(x: 4, y: 2)
            }

            Text(currentAccount.name)
                .font(.system(size: settings.scaled(32), weight: .semibold, design: .serif))
                .foregroundStyle(settings.titleColor)
                .padding(.top, 16)

            Text("Member since \(currentAccount.memberSince) · \(joinedGroups.count) group\(joinedGroups.count == 1 ? "" : "s")")
                .font(.system(size: settings.scaled(16)))
                .foregroundStyle(settings.secondaryTextColor)
                .padding(.top, 6)

            Text("Community score: \(currentAccount.score) points")
                .font(.system(size: settings.scaled(15), weight: .semibold))
                .foregroundStyle(settings.terracottaColor)
                .padding(.top, 8)

            FlowLayout(spacing: 10) {
                ForEach(interests, id: \.self) { interest in
                    Text(interest)
                        .font(.system(size: settings.scaled(15), weight: .semibold))
                        .foregroundStyle(settings.darkGreenColor)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(settings.adaptiveColor(normal: chipGreenFill, highContrast: settings.selectedFillColor))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(settings.adaptiveColor(normal: chipGreenBorder.opacity(0.6), highContrast: .black), lineWidth: settings.borderLineWidth))
                }
            }
            .padding(.top, 14)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: settings.scaled(14), weight: .semibold))
            .kerning(1.4)
            .foregroundStyle(settings.secondaryTextColor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 12)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(settings.cardFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
        )
        .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 3)
    }

    private var divider: some View {
        Divider()
            .padding(.leading, 74)
    }

    private func iconTile(_ icon: String, bg: Color) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(bg)
            .frame(width: 44, height: 44)
            .overlay(
                Image(systemName: icon)
                    .font(.system(size: settings.scaled(19), weight: .medium))
                    .foregroundStyle(settings.primaryTextColor)
            )
    }

    private func navRow(icon: String, iconBG: Color, title: String, subtitle: String, action: (() -> Void)? = nil) -> some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 14) {
                iconTile(icon, bg: iconBG)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: settings.scaled(17), weight: .bold))
                        .foregroundStyle(.black)
                    Text(subtitle)
                        .font(.system(size: settings.scaled(14)))
                        .foregroundStyle(settings.secondaryTextColor)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: settings.scaled(15), weight: .semibold))
                    .foregroundStyle(settings.secondaryTextColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(icon: String, iconBG: Color, title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            iconTile(icon, bg: iconBG)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: settings.scaled(17), weight: .bold))
                    .foregroundStyle(.black)
                Text(subtitle)
                    .font(.system(size: settings.scaled(14)))
                    .foregroundStyle(settings.secondaryTextColor)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(settings.darkGreenColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var textSizeRow: some View {
        HStack(spacing: 14) {
            iconTile("textformat", bg: iconAmberBG)
            VStack(alignment: .leading, spacing: 3) {
                Text("Text size")
                    .font(.system(size: settings.scaled(17), weight: .bold))
                    .foregroundStyle(.black)
                Text("Makes all writing bigger")
                    .font(.system(size: settings.scaled(14)))
                    .foregroundStyle(settings.secondaryTextColor)
            }
            Spacer()
            HStack(spacing: 10) {
                textSizeButton("A\u{2212}") {
                    if settings.textSize > settings.minTextSize { settings.textSize -= 1 }
                }
                .accessibilityLabel("Decrease text size")
                .accessibilityHint("Current size \(settings.textSize) of \(settings.maxTextSize)")
                Text("\(settings.textSize) / \(settings.maxTextSize)")
                    .font(.system(size: settings.scaled(16), weight: .semibold))
                    .foregroundStyle(.black)
                    .fixedSize()
                    .accessibilityLabel("Text size \(settings.textSize) of \(settings.maxTextSize)")
                textSizeButton("A+") {
                    if settings.textSize < settings.maxTextSize { settings.textSize += 1 }
                }
                .accessibilityLabel("Increase text size")
                .accessibilityHint("Current size \(settings.textSize) of \(settings.maxTextSize)")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func textSizeButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: settings.scaled(16), weight: .bold))
                .foregroundStyle(settings.darkGreenColor)
                .frame(width: 44, height: 40)
                .background(settings.adaptiveColor(normal: iconGreenBG, highContrast: settings.selectedFillColor))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var signOutRow: some View {
        Button {
            onSignOut?()
        } label: {
            HStack(spacing: 14) {
                iconTile("rectangle.portrait.and.arrow.right", bg: iconPinkBG)
                Text("Sign out")
                    .font(.system(size: settings.scaled(17), weight: .bold))
                    .foregroundStyle(signOutRed)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var supportSheet: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Talk to a person")
                        .font(.system(size: settings.scaled(28), weight: .semibold, design: .serif))
                        .foregroundStyle(settings.titleColor)

                    Text("Free support contacts")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.black)

                    VStack(spacing: 0) {
                        supportLinkRow(
                            title: "Lifeline call",
                            subtitle: "24/7 crisis support in Australia",
                            value: "13 11 14"
                        )
                        supportDivider
                        supportLinkRow(
                            title: "Lifeline SMS",
                            subtitle: "Text support",
                            value: "0477 13 11 14"
                        )
                        supportDivider
                        supportLinkRow(
                            title: "Lifeline web chat",
                            subtitle: "Open online crisis chat",
                            value: "lifeline.org.au"
                        )
                    }
                    .background(settings.cardFillColor)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
                    )

                    Text("Emergency contact")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.black)

                    VStack(alignment: .leading, spacing: 14) {
                        Text(emergencyContactName)
                            .font(.system(size: settings.scaled(20), weight: .bold))
                            .foregroundStyle(.black)
                        Text("\(emergencyContactRelationship) • \(emergencyContactPhone)")
                            .font(.system(size: settings.scaled(15)))
                            .foregroundStyle(settings.secondaryTextColor)

                        Button {
                            showSupportSheet = false
                            showEmergencyContactEditor = true
                        } label: {
                            Text("Update details")
                                .font(.system(size: settings.scaled(15), weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(settings.accentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                    .background(settings.cardFillColor)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
                    )
                }
                .padding(22)
            }
            .background(
                LinearGradient(
                    colors: settings.backgroundGradient,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        showSupportSheet = false
                    }
                    .foregroundStyle(settings.accentColor)
                }
            }
        }
    }

    private var howConnectWorksSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 0)

                Text("How Connect works")
                    .font(.system(size: settings.scaled(28), weight: .semibold, design: .serif))
                    .foregroundStyle(settings.titleColor)

                Text("Connect helps people find groups they care about, join conversations, and stay close to their community in a simple and friendly way. You can choose interests, join groups, chat with other members, and manage your profile whenever you need.")
                    .font(.system(size: settings.scaled(16)))
                    .foregroundStyle(settings.secondaryTextColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)

                Image("Connect")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 110, height: 110)
                    .padding(.top, 8)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(24)
            .background(
                LinearGradient(
                    colors: settings.backgroundGradient,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        showHowConnectWorks = false
                    }
                    .foregroundStyle(settings.accentColor)
                }
            }
        }
    }

    private var privacySheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("Privacy")
                    .font(.system(size: settings.scaled(28), weight: .semibold, design: .serif))
                    .foregroundStyle(settings.titleColor)

                Text("Choose who can see your account details in Connect. You can change this at any time.")
                    .font(.system(size: settings.scaled(16)))
                    .foregroundStyle(settings.secondaryTextColor)

                privacyOptionCard(
                    title: "Private",
                    subtitle: "Only approved people can see your account details.",
                    isSelected: settings.accountIsPrivate
                ) {
                    settings.accountIsPrivate = true
                }

                privacyOptionCard(
                    title: "Public",
                    subtitle: "People in Connect can see your basic account details.",
                    isSelected: !settings.accountIsPrivate
                ) {
                    settings.accountIsPrivate = false
                }

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(22)
            .background(
                LinearGradient(
                    colors: settings.backgroundGradient,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        showPrivacySheet = false
                    }
                    .foregroundStyle(settings.accentColor)
                }
            }
        }
    }

    private func privacyOptionCard(
        title: String,
        subtitle: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: settings.scaled(17), weight: .bold))
                        .foregroundStyle(.black)
                    Text(subtitle)
                        .font(.system(size: settings.scaled(14)))
                        .foregroundStyle(settings.secondaryTextColor)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: settings.scaled(22), weight: .semibold))
                    .foregroundStyle(isSelected ? settings.accentColor : settings.secondaryTextColor)
            }
            .padding(16)
            .background(settings.cardFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        isSelected ? settings.accentBorderColor : (settings.extraContrast ? .black : Color.clear),
                        lineWidth: isSelected ? 2 : settings.borderLineWidth
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityLabel("\(title). \(subtitle)")
    }

    private func supportLinkRow(title: String, subtitle: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: settings.scaled(17), weight: .bold))
                .foregroundStyle(.black)
            Text(subtitle)
                .font(.system(size: settings.scaled(14)))
                .foregroundStyle(settings.secondaryTextColor)
            Text(value)
                .font(.system(size: settings.scaled(15), weight: .semibold))
                .foregroundStyle(settings.terracottaColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var supportDivider: some View {
        Divider()
            .padding(.leading, 16)
    }

    private var emergencyContactEditor: some View {
        NavigationStack {
            VStack(spacing: 16) {
                contactField("Name", text: $emergencyContactName)
                contactField("Relationship", text: $emergencyContactRelationship)
                contactField("Phone number", text: $emergencyContactPhone)
                    .keyboardType(.phonePad)

                Button {
                    showEmergencyContactEditor = false
                } label: {
                    Text("Save")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(settings.darkGreenColor)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(22)
            .background(
                LinearGradient(
                    colors: settings.backgroundGradient,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Emergency contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        showEmergencyContactEditor = false
                    }
                    .foregroundStyle(settings.secondaryTextColor)
                }
            }
        }
    }

    private func contactField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: settings.scaled(14), weight: .semibold))
                .foregroundStyle(settings.secondaryTextColor)
            TextField(title, text: text)
                .font(.system(size: settings.scaled(16)))
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(settings.controlFillColor)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(settings.accentBorderColor, lineWidth: settings.borderLineWidth)
                )
        }
    }
}

#Preview {
    ProfileView(onBack: {})
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
}
