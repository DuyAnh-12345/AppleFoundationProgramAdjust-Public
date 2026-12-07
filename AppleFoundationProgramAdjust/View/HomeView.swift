//
//  HomeView.swift
//  AppleFoundationProgramAdjust
//
//  The main hub of the app after setup. It greets the user, and holds the
//  bottom bar with the Home, Chats and Score tabs (Chats and Score are
//  placeholders for now). The Home tab lets the person search groups,
//  switch between "Browse Groups" (suggestions matching their chosen
//  interests, narrowable with filter chips) and "Your Groups" (groups
//  they have joined, plus the Create Group button). Each group appears
//  as a card with a picture, name, activity info and a View link. The
//  profile button in the corner opens the profile page.
//

import SwiftUI

enum HomeTab {
    case home, chats, score
}

struct HomeView: View {
    var onSignOut: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var selectedTab: HomeTab = .home
    @State private var showProfile = false
    @State private var isKeyboardVisible = false
    @State private var userInterests: [String]
    @State private var groups: [GroupItem] = []
    @State private var pendingChatGroupID: GroupItem.ID?
    @State private var joinedGroupsHandle: UInt?
    @State private var isSyncingGroups = false
    @State private var groupsObserverHandle: UInt?
    @State private var groupsChangeHandle: UInt?

    private let firebase = FirebaseService.shared

    init(selectedInterests: [String] = [], onSignOut: (() -> Void)? = nil) {
        self.onSignOut = onSignOut
        _userInterests = State(initialValue: selectedInterests)
    }

    private var joinedGroupFingerprint: String {
        groups.filter(\.isJoined).map(\.id.uuidString).sorted().joined()
    }

    private var tanBar: Color {
        settings.adaptiveColor(normal: Color(red: 0.87, green: 0.76, blue: 0.61), highContrast: Color(red: 0.82, green: 0.72, blue: 0.58))
    }

    private var currentAccount: TestAccount {
        accountStore.currentAccount
    }

    var body: some View {
        ZStack {
            if showProfile {
                ProfileView(
                    interests: userInterests,
                    joinedGroups: groups.filter(\.isJoined),
                    onBack: { showProfile = false },
                    onInterestsChanged: { userInterests = $0 },
                    onSignOut: {
                        showProfile = false
                        onSignOut?()
                    },
                    onTourFinished: {
                        // Only auto-return if we arrived here via the guided
                        // Home tour (still paused on step 0) — a normal visit
                        // to Profile should leave the person right where they are.
                        if tutorial.homeTourStep == 0 {
                            showProfile = false
                            tutorial.advanceHomeTour(totalSteps: 4, accountStore: accountStore)
                        }
                    }
                )
                .transition(.opacity)
            } else {
                mainView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showProfile)
    }

    private var mainView: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 200, height: 200)
                .blur(radius: 10)
                .offset(x: -160, y: -350)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.85 : 0.65))
                .frame(width: 240, height: 240)
                .blur(radius: 10)
                .offset(x: 170, y: -230)
                .accessibilityHidden(true)

            Group {
                switch selectedTab {
                case .home:
                    HomeContentView(
                        selectedInterests: userInterests,
                        groups: $groups,
                        showProfile: $showProfile,
                        onGoToChat: { group in
                            pendingChatGroupID = group.id
                            selectedTab = .chats
                        },
                        onUpdateGroupMembership: { group, shouldJoin in
                            updateSharedMembership(for: group, shouldJoin: shouldJoin)
                        }
                    )
                case .chats:
                    ChatListView(
                        groups: groups.filter(\.isJoined),
                        onLeaveGroup: { group in
                            updateSharedMembership(for: group, shouldJoin: false)
                        },
                        pendingThreadGroupID: $pendingChatGroupID
                    )
                case .score:
                    ScoreBoardView(groups: groups)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isKeyboardVisible {
                tabBar
            }
        }
        .onAppear {
            if userInterests.isEmpty {
                userInterests = currentAccount.interests
            } else if userInterests != currentAccount.interests {
                accountStore.syncCurrentInterests(userInterests)
            }
            loadCustomGroupsFromFirebase()
            startCustomGroupsObserver()
            migrateLegacyJoinedGroupsIfNeeded()
        }
        .onDisappear {
            stopCustomGroupsObserver()
        }
        .onChange(of: accountStore.currentAccountID) { _, _ in
            userInterests = currentAccount.interests
        }
        .onChange(of: joinedGroupFingerprint) { _, _ in syncJoinedGroupsToFirebase() }
        .onChange(of: tutorial.shouldSwitchToChats) { _, shouldSwitch in
            if shouldSwitch {
                tutorial.shouldSwitchToChats = false
                selectedTab = .chats
            }
        }
        .onChange(of: tutorial.shouldSwitchToScore) { _, shouldSwitch in
            if shouldSwitch {
                tutorial.shouldSwitchToScore = false
                selectedTab = .score
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
    }

    // MARK: - Group membership sync

    private func syncJoinedGroupsToFirebase() {
        guard !isSyncingGroups else { return }
        guard let uid = accountStore.currentAccount.firebaseUID ?? firebase.currentUID else { return }
        let joinedIDs = groups.filter(\.isJoined).map(\.id.uuidString)
        Task {
            try? await firebase.saveJoinedGroups(uid: uid, groupIDs: joinedIDs)
        }
    }

    private func loadJoinedGroupsFromFirebase() {
        guard let uid = accountStore.currentAccount.firebaseUID ?? firebase.currentUID else { return }
        Task {
            let joinedIDs = try? await firebase.fetchJoinedGroups(uid: uid)
            guard let joinedIDs, !joinedIDs.isEmpty else { return }
            let localIDs = Set(groups.map(\.id.uuidString))
            let hasAnyMatch = joinedIDs.contains { localIDs.contains($0) }
            guard hasAnyMatch else { return }
            isSyncingGroups = true
            applyJoinedGroupIDs(joinedIDs)
            isSyncingGroups = false
        }
    }

    private func startJoinedGroupsObserver() {
        guard let uid = accountStore.currentAccount.firebaseUID ?? firebase.currentUID else { return }
        joinedGroupsHandle = firebase.observeJoinedGroups(uid: uid) { joinedIDs in
            Task { @MainActor in
                let localIDs = Set(groups.map(\.id.uuidString))
                guard joinedIDs.isEmpty || joinedIDs.contains(where: { localIDs.contains($0) }) else { return }
                isSyncingGroups = true
                applyJoinedGroupIDs(joinedIDs)
                isSyncingGroups = false
            }
        }
    }

    private func stopJoinedGroupsObserver() {
        guard let handle = joinedGroupsHandle else { return }
        let uid = accountStore.currentAccount.firebaseUID ?? firebase.currentUID ?? ""
        firebase.removeJoinedGroupsObserver(uid: uid, handle: handle)
        joinedGroupsHandle = nil
    }

    private func applyJoinedGroupIDs(_ joinedIDs: [String]) {
        for i in groups.indices {
            let shouldBeJoined = joinedIDs.contains(groups[i].id.uuidString)
            if groups[i].isJoined != shouldBeJoined {
                groups[i].isJoined = shouldBeJoined
            }
        }
    }

    // MARK: - Custom groups sync

    private func loadCustomGroupsFromFirebase() {
        Task {
            guard let remoteGroups = try? await firebase.fetchAllGroups() else { return }
            await MainActor.run {
                for groupData in remoteGroups {
                    merge(groupData: groupData)
                }
            }
        }
    }

    private func startCustomGroupsObserver() {
        groupsObserverHandle = firebase.observeNewGroups { groupData in
            Task { @MainActor in
                merge(groupData: groupData)
            }
        }

        groupsChangeHandle = firebase.observeGroupChanges { groupData in
            Task { @MainActor in
                merge(groupData: groupData)
            }
        }
    }

    private func stopCustomGroupsObserver() {
        guard let handle = groupsObserverHandle else { return }
        firebase.removeGroupsObserver(handle: handle)
        groupsObserverHandle = nil

        if let handle = groupsChangeHandle {
            firebase.removeGroupsObserver(handle: handle)
            groupsChangeHandle = nil
        }
    }

    private func currentUID() -> String? {
        accountStore.currentAccount.firebaseUID ?? firebase.currentUID
    }

    private func merge(groupData: GroupData) {
        guard let item = groupData.toGroupItem(currentUID: currentUID()) else { return }

        if let index = groups.firstIndex(where: { $0.id == item.id }) {
            groups[index].memberCount = item.memberCount
            groups[index].points = item.points
            groups[index].isJoined = item.isJoined
            groups[index].interests = item.interests
            groups[index].maxMembers = item.maxMembers
        } else {
            groups.insert(item, at: 0)
        }
    }

    private func migrateLegacyJoinedGroupsIfNeeded() {
        guard let uid = currentUID() else { return }

        Task {
            guard let joinedIDs = try? await firebase.fetchJoinedGroups(uid: uid) else { return }

            for joinedID in joinedIDs {
                guard
                    let group = groups.first(where: { $0.id.uuidString == joinedID })
                else { continue }

                let fallback = GroupData(from: group, memberUIDs: [uid])
                let updated = try? await firebase.updateGroupMembership(
                    groupID: joinedID,
                    uid: uid,
                    shouldJoin: true,
                    pointDelta: 3,
                    fallback: fallback
                )

                if let updated {
                    await MainActor.run {
                        merge(groupData: updated)
                    }
                }
            }
        }
    }

    private func updateSharedMembership(for group: GroupItem, shouldJoin: Bool) {
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            groups[index] = group
        }
        syncJoinedGroupsToFirebase()

        guard let uid = currentUID() else { return }
        let fallbackMemberUIDs = shouldJoin ? [uid] : []
        let fallback = GroupData(from: group, memberUIDs: fallbackMemberUIDs)

        Task {
            let updated = try? await firebase.updateGroupMembership(
                groupID: group.id.uuidString,
                uid: uid,
                shouldJoin: shouldJoin,
                pointDelta: 3,
                fallback: fallback
            )

            guard let updated else { return }
            await MainActor.run {
                merge(groupData: updated)
            }
        }
    }

    private func placeholderTab(title: String, icon: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: settings.scaled(52)))
                .foregroundStyle(Color.black.opacity(0.6))
            Text(title)
                .font(.system(size: settings.scaled(30), weight: .semibold, design: .serif))
                .foregroundStyle(settings.titleColor)
            Text("Coming soon")
                .font(.system(size: settings.scaled(16)))
                .foregroundStyle(settings.secondaryTextColor)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var tabBar: some View {
        HStack {
            tabItem(.home, icon: "house", label: "Home")
            Spacer()
            tabItem(.chats, icon: "bubble.left", label: "Chats")
            Spacer()
            tabItem(.score, icon: "medal", label: "Score")
        }
        .padding(.horizontal, 44)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .background(tanBar)
    }

    private func tabItem(_ tab: HomeTab, icon: String, label: String) -> some View {
        Button {
            selectedTab = tab
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: settings.scaled(24), weight: .medium))
                    .foregroundStyle(.black)
                    .frame(width: 52, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(selectedTab == tab ? Color(red: 0.99, green: 0.96, blue: 0.90) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(selectedTab == tab ? Color.black : Color.clear, lineWidth: settings.extraContrast ? 2 : 1.4)
                    )
                Text(label)
                    .font(.system(size: settings.scaled(13), weight: .semibold))
                    .foregroundStyle(.black)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selectedTab == tab ? [.isSelected] : [])
        .accessibilityHint("Switch to \(label) tab")
    }
}

struct HomeContentView: View {
    var selectedInterests: [String] = []
    @Binding var groups: [GroupItem]
    @Binding var showProfile: Bool
    var onGoToChat: (GroupItem) -> Void = { _ in }
    var onUpdateGroupMembership: (GroupItem, Bool) -> Void = { _, _ in }

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var searchText = ""
    @State private var showYourGroups = false
    @State private var selectedFilters: Set<String> = []
    @State private var showCreateGroup = false
    @State private var selectedGroupID: GroupItem.ID?
    @State private var profileButtonFrame: CGRect = .zero
    @State private var filterChipsFrame: CGRect = .zero
    @State private var groupCardFrame: CGRect = .zero
    @State private var createGroupFrame: CGRect = .zero

    private var filters: [String] {
        if selectedInterests.isEmpty {
            var seen: Set<String> = []
            return groups.compactMap { seen.insert($0.category).inserted ? $0.category : nil }
        }
        return selectedInterests
    }

    private var currentAccount: TestAccount {
        accountStore.currentAccount
    }


    private var joinedGroups: [GroupItem] {
        groups.filter { $0.isJoined }
    }

    private var browseGroups: [GroupItem] {
        groups.filter { group in
            let matchesInterests = filters.contains(group.category)
            let matchesFilter = selectedFilters.isEmpty || selectedFilters.contains(group.category)
            let matchesSearch = searchText.isEmpty || group.name.localizedCaseInsensitiveContains(searchText)
            return matchesInterests && matchesFilter && matchesSearch
        }
    }

    private var dateText: String {
        Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private var selectedGroupIndex: Int? {
        guard let selectedGroupID else { return nil }
        return groups.firstIndex(where: { $0.id == selectedGroupID })
    }

    var body: some View {
        ZStack {
            if let selectedGroupIndex {
                GroupDetailView(
                    group: $groups[selectedGroupIndex],
                    allGroups: groups,
                    onBack: { selectedGroupID = nil },
                    onGoToChat: { group in onGoToChat(group) },
                    onMembershipChange: { group, shouldJoin in
                        onUpdateGroupMembership(group, shouldJoin)
                    }
                )
                .transition(.opacity)
            } else if showCreateGroup {
                CreateGroupView(
                    onBack: { showCreateGroup = false },
                    onCreate: { group in
                        groups.insert(group, at: 0)
                        accountStore.recordGroupCreated()
                        Task {
                            let uid = accountStore.currentAccount.firebaseUID ?? FirebaseService.shared.currentUID
                            let memberUIDs = uid.map { [$0] } ?? []
                            try? await FirebaseService.shared.saveGroup(GroupData(from: group, memberUIDs: memberUIDs))
                        }
                        showCreateGroup = false
                    },
                    onTourFinished: {
                        // Only auto-return if we arrived here via the guided
                        // Home tour (still paused on step 3) — a normal visit
                        // to Create Group should leave the person right where they are.
                        if tutorial.homeTourStep == 3 {
                            showCreateGroup = false
                            tutorial.advanceHomeTour(totalSteps: homeTourSteps.count, accountStore: accountStore)
                        }
                    }
                )
                .transition(.opacity)
            } else {
                homeContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showCreateGroup)
        .animation(.easeInOut(duration: 0.25), value: selectedGroupID)
    }

    private let homeTourSteps: [TutorialStep] = [
        TutorialStep(
            title: "Profile settings",
            bodyText: "You can always change your interests in profile settings, adjust visual settings for accessibility, get help from the Connect team, and even do the tutorial again anytime.",
            position: .top
        ),
        TutorialStep(
            title: "Your interests",
            bodyText: "These are your interests. You can tap them to filter the groups and find communities that match what you enjoy.",
            position: .center
        ),
        TutorialStep(
            title: "Start with a group",
            bodyText: "Connect is all about people. Browse groups that match your interests and tap \"View\" to explore them before choosing one.",
            position: .bottom
        ),
        TutorialStep(
            title: "Create your own group",
            bodyText: "If you couldn't find a group that feels right for you, you can always create your own. Start a new group and invite others to join your community.",
            position: .top
        ),
    ]

    private var homeContent: some View {
        ZStack {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 24)
                    .padding(.top, 8)

                searchBar
                    .padding(.horizontal, 24)
                    .padding(.top, 18)

                segmentedTabs
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                ScrollView(showsIndicators: false) {
                    if showYourGroups {
                        yourGroupsSection
                    } else {
                        browseSection
                    }
                }
                .padding(.top, 18)
            }

            if tutorial.showWelcomePopup {
                WelcomePopup(
                    userName: currentAccount.name,
                    onSkip: { tutorial.skipWelcome(accountStore) },
                    onStart: { tutorial.startHomeTour() }
                )
            }

            if let step = tutorial.homeTourStep, step < homeTourSteps.count {
                let tourStep = homeTourSteps[step]
                let frame: CGRect = {
                    switch step {
                    case 0: return profileButtonFrame
                    case 1: return filterChipsFrame
                    case 2: return groupCardFrame
                    case 3: return createGroupFrame
                    default: return .zero
                    }
                }()
                SpotlightOverlay(
                    spotlightFrame: frame,
                    step: step,
                    totalSteps: homeTourSteps.count,
                    title: tourStep.title,
                    bodyText: tourStep.bodyText,
                    tooltipBelow: step != 2,
                    onNext: {
                        if step == 0 {
                            // Take them into Profile itself for a proper
                            // rundown, rather than just pointing at the button.
                            showProfile = true
                        } else if step == 2 {
                            showYourGroups = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                tutorial.advanceHomeTour(totalSteps: homeTourSteps.count, accountStore: accountStore)
                            }
                        } else if step == 3 {
                            // Take them into Create Group for a proper rundown.
                            showCreateGroup = true
                        } else {
                            tutorial.advanceHomeTour(totalSteps: homeTourSteps.count, accountStore: accountStore)
                        }
                    },
                    onBack: {
                        if step == 3 {
                            // Step 3 spotlights the Your Groups tab; switch back to
                            // Browse so step 2's group-card frame is valid again.
                            showYourGroups = false
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                tutorial.retreatHomeTour()
                            }
                        } else {
                            tutorial.retreatHomeTour()
                        }
                    }
                )
            }
        }
        .onAppear { tutorial.triggerWelcome(hasSeenHomeTour: accountStore.currentAccount.hasSeenHomeTour) }
        .animation(.easeInOut(duration: 0.3), value: tutorial.showWelcomePopup)
        .animation(.easeInOut(duration: 0.3), value: tutorial.homeTourStep)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Welcome \(currentAccount.name)!")
                    .font(.system(size: settings.scaled(32), weight: .semibold, design: .serif))
                    .foregroundStyle(settings.titleColor)
                Text(dateText)
                    .font(.system(size: settings.scaled(15), weight: .medium))
                    .foregroundStyle(settings.terracottaColor)
            }
            Spacer()
            Button {
                showProfile = true
            } label: {
                Group {
                    if let photo = settings.profileImage {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "person.circle")
                            .font(.system(size: settings.scaled(32), weight: .regular))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(settings.mutedFillColor)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.black, lineWidth: settings.borderLineWidth)
                )
                .captureFrame(to: $profileButtonFrame)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
            .accessibilityHint("Open your profile settings")
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.black.opacity(0.4))
                .accessibilityHidden(true)
            TextField("Search for groups", text: $searchText)
                .font(.system(size: settings.scaled(16)))
                .accessibilityLabel("Search for groups")
            Image(systemName: "mic")
                .foregroundStyle(Color.black.opacity(0.5))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(settings.controlFillColor)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.black, lineWidth: settings.borderLineWidth))
    }

    private var segmentedTabs: some View {
        HStack(spacing: 0) {
            segmentTab("Browse Groups", active: !showYourGroups) { showYourGroups = false }
            segmentTab("Your Groups", active: showYourGroups) { showYourGroups = true }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func segmentTab(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: settings.scaled(16), weight: .semibold))
                .foregroundStyle(active ? .white : settings.primaryTextColor)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(active ? settings.darkGreenColor : settings.mutedFillColor)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }

    private var browseSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Spotlight the label together with the chips so the tour's
            // cutout doesn't slice through the "Filter by interests" title.
            VStack(alignment: .leading, spacing: 0) {
                Text("Filter by interests")
                    .font(.system(size: settings.scaled(16), weight: .medium))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 24)

                FlowLayout(spacing: 12) {
                    ForEach(filters, id: \.self) { filter in
                        filterChip(filter)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
            }
            .captureFrame(to: $filterChipsFrame)

            LazyVStack(spacing: 22) {
                ForEach(browseGroups) { group in
                    GroupCard(group: group, onView: { selectedGroupID = group.id })
                        .captureFrameIf(group.id == browseGroups.first?.id, to: $groupCardFrame)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 24)
        }
    }

    private var yourGroupsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button {
                    showCreateGroup = true
                } label: {
                    Text("+ Create Group")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(
                            Capsule()
                                .fill(settings.accentColor)
                                .shadow(color: .black.opacity(0.12), radius: 4, x: 0, y: 3)
                        )
                        .overlay(Capsule().stroke(.black, lineWidth: settings.extraContrast ? 2 : 0))
                        .captureFrame(to: $createGroupFrame)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Create Group")
                .accessibilityHint("Start a new group")

                Spacer()

                Text("\(joinedGroups.count) groups joined")
                    .font(.system(size: settings.scaled(15), weight: .medium))
                    .foregroundStyle(settings.terracottaColor)
            }
            .padding(.horizontal, 24)

            LazyVStack(spacing: 22) {
                ForEach(joinedGroups) { group in
                    GroupCard(group: group, onView: { selectedGroupID = group.id })
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
    }

    private func filterChip(_ filter: String) -> some View {
        let isSelected = selectedFilters.contains(filter)
        return Button {
            if isSelected {
                selectedFilters.remove(filter)
            } else {
                selectedFilters.insert(filter)
            }
        } label: {
            Text(filter)
                .font(.system(size: settings.scaled(16), weight: .medium))
                .foregroundStyle(.black)
                .padding(.horizontal, 20)
                .frame(height: 42)
                .background(isSelected ? settings.chipSelectedFill : settings.controlFillColor)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(
                        isSelected ? settings.accentColor : settings.accentBorderColor,
                        lineWidth: isSelected ? max(settings.borderLineWidth, 2) : settings.borderLineWidth
                    )
                )
                .shadow(color: .black.opacity(isSelected ? 0.12 : 0.05), radius: 3, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(filter)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(isSelected ? "Remove \(filter) filter" : "Filter by \(filter)")
    }
}

struct GroupCard: View {
    let group: GroupItem
    var onView: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Button {
            onView?()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    GroupPhotoContent(group: group)
                        .frame(height: 170)
                        .clipped()
                }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Text(group.category)
                            .font(.system(size: settings.scaled(14), weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(settings.darkGreenColor)
                            .clipShape(Capsule())
                            .padding(10)
                    }
                    .padding(8)

                VStack(alignment: .leading, spacing: 8) {
                    Text(group.name)
                        .font(.system(size: settings.scaled(21), weight: .bold))
                        .foregroundStyle(.black)

                    HStack {
                        Text("Last active \(group.lastActive)  •  \(group.memberCount) joined")
                            .font(.system(size: settings.scaled(14)))
                            .foregroundStyle(settings.secondaryTextColor)
                        Spacer()
                        HStack(spacing: 4) {
                            Text("View")
                            Image(systemName: "arrow.right")
                        }
                        .font(.system(size: settings.scaled(15), weight: .semibold))
                        .foregroundStyle(settings.terracottaColor)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
                .padding(.top, 6)
            }
            .background(settings.cardFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
            )
            .shadow(color: .black.opacity(0.12), radius: 6, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(group.name), \(group.category). Last active \(group.lastActive), \(group.memberCount) members joined")
        .accessibilityHint("Open this group")
    }
}

struct ScoreBoardView: View {
    let groups: [GroupItem]

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var selectedBadge: ScoreBadge? = nil
    @State private var progressCardsFrame: CGRect = .zero
    @State private var badgesFrame: CGRect = .zero
    @State private var leaderboardFrame: CGRect = .zero

    private let weeklyTarget = 3

    private var currentAccount: TestAccount {
        accountStore.currentAccount
    }

    private var joinedGroups: [GroupItem] {
        groups.filter(\.isJoined)
    }

    private var individualCompleted: Int {
        let individual = currentAccount.completedTaskPrompts.subtracting(sharedTaskPrompts)
        return min(individual.count, weeklyTarget)
    }

    private var sharedCompleted: Int {
        let shared = currentAccount.completedTaskPrompts.intersection(sharedTaskPrompts)
        return min(shared.count, weeklyTarget)
    }

    private var weeklyGoalProgress: Double {
        Double(individualCompleted + sharedCompleted) / Double(weeklyTarget * 2)
    }

    private var progressMessage: String {
        switch individualCompleted + sharedCompleted {
        case 0...1:
            return "A strong start. Keep going to unlock more team rewards."
        case 2...4:
            return "You are moving well this week. One more push helps your team climb."
        default:
            return "You are nearly there. Finish both tracks to lock in Dream Team."
        }
    }

    private var sortedGroups: [GroupItem] {
        groups.sorted { lhs, rhs in
            let lhsPoints = effectivePoints(for: lhs)
            let rhsPoints = effectivePoints(for: rhs)
            if lhsPoints == rhsPoints {
                return lhs.name < rhs.name
            }
            return lhsPoints > rhsPoints
        }
    }

    private var currentTeam: GroupItem? {
        joinedGroups.sorted(by: { effectivePoints(for: $0) > effectivePoints(for: $1) }).first
        ?? sortedGroups.first(where: { currentAccount.interests.contains($0.category) })
    }

    private var leaderboardEntries: [LeaderboardEntry] {
        let ranked = sortedGroups.enumerated().map { index, group in
            LeaderboardEntry(
                rank: index + 1,
                group: group,
                points: effectivePoints(for: group),
                isCurrent: group.id == currentTeam?.id
            )
        }

        guard let currentTeam,
              let currentEntry = ranked.first(where: { $0.group.id == currentTeam.id }) else {
            return Array(ranked.prefix(5))
        }

        var visible = Array(ranked.prefix(5))
        if visible.contains(where: { $0.group.id == currentTeam.id }) == false {
            visible = [currentEntry] + visible.dropLast()
            visible.sort { $0.rank < $1.rank }
        }
        return visible
    }

    private var badges: [ScoreBadge] {
        [.onARoll, .firstStep, .dreamTeam, .helpingHand, .locked]
    }

    private let scoreTourSteps: [TutorialStep] = [
        TutorialStep(
            title: "Track your progress",
            bodyText: "Individual and shared tasks each count toward your weekly goal. Complete both to keep your team's momentum going.",
            position: .center
        ),
        TutorialStep(
            title: "Earn badges",
            bodyText: "Badges celebrate your streaks and milestones. Tap one to see what it takes to unlock it.",
            position: .center
        ),
        TutorialStep(
            title: "Team leaderboard",
            bodyText: "See how your groups rank against everyone else in Connect, and keep completing tasks together to climb higher.",
            position: .center
        ),
    ]

    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        // The scroll-to id sits on the title + cards together
                        // (matching the Badges/Leaderboard sections below) so
                        // scrolling here doesn't push the page title off the
                        // top of the screen and crowd the tour tooltip.
                        VStack(alignment: .leading, spacing: 22) {
                            Text("This week’s progress")
                                .font(.system(size: settings.scaled(30), weight: .semibold, design: .serif))
                                .foregroundStyle(settings.titleColor)

                            HStack(spacing: 14) {
                                ScoreProgressCard(
                                    value: individualCompleted,
                                    total: weeklyTarget,
                                    title: "Individual tasks",
                                    subtitle: "completed"
                                )
                                ScoreProgressCard(
                                    value: sharedCompleted,
                                    total: weeklyTarget,
                                    title: "Shared tasks",
                                    subtitle: "completed"
                                )
                            }
                            .captureFrame(to: $progressCardsFrame)
                        }
                        .id("scoreProgress")

                        VStack(alignment: .leading, spacing: 14) {
                            Text("Weekly Goal")
                                .font(.system(size: settings.scaled(21), weight: .bold, design: .serif))
                                .foregroundStyle(.black)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.black.opacity(0.08))
                                        .frame(height: 5)

                                    Capsule()
                                        .fill(settings.accentColor)
                                        .frame(width: max(28, geo.size.width * weeklyGoalProgress), height: 5)
                                }
                            }
                            .frame(height: 5)

                            Text(progressMessage)
                                .font(.system(size: settings.scaled(15)))
                                .foregroundStyle(settings.secondaryTextColor)
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            Text("Badges earned")
                                .font(.system(size: settings.scaled(21), weight: .bold, design: .serif))
                                .foregroundStyle(.black)

                            HStack(alignment: .top, spacing: 12) {
                                ForEach(badges, id: \.self) { badge in
                                    ScoreBadgeIcon(
                                        badge: badge,
                                        isSelected: selectedBadge == badge,
                                        isUnlocked: isBadgeUnlocked(badge)
                                    )
                                    .onTapGesture {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            selectedBadge = selectedBadge == badge ? nil : badge
                                        }
                                    }
                                }
                            }
                            .captureFrame(to: $badgesFrame)

                            if let selected = selectedBadge, let details = badgeDetails(for: selected) {
                                ScoreBadgeCallout(
                                    title: details.title,
                                    message: details.message,
                                    backgroundColor: ScoreBadgeIcon.badgeBackgroundColor(for: selected),
                                    textColor: ScoreBadgeIcon.badgeTextColor(for: selected)
                                )
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .id("scoreBadges")

                        VStack(alignment: .leading, spacing: 16) {
                            // Only the title is spotlighted (not the whole list,
                            // which can be up to 5 rows tall) so the tour's
                            // tooltip always fits on screen below it.
                            Text("Team leaderboard")
                                .font(.system(size: settings.scaled(31), weight: .bold, design: .serif))
                                .foregroundStyle(.black)
                                .captureFrame(to: $leaderboardFrame)

                            ForEach(leaderboardEntries) { entry in
                                TeamLeaderboardRow(
                                    entry: entry,
                                    displayName: entry.isCurrent ? "\(entry.group.name) (you)" : entry.group.name
                                )
                            }
                        }
                        .id("scoreLeaderboard")
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 36)
                }
                .onChange(of: tutorial.scoreTourStep) { oldStep, newStep in
                    guard let newStep else { return }
                    // Skip the forced scroll only when the tour is just
                    // starting fresh on step 0 (oldStep == nil) — the page is
                    // already sitting at the top then, and re-issuing a
                    // scroll-to-top there pushes it past its natural resting
                    // position, up under the status bar. Stepping back to 0
                    // from a later step still needs to scroll back up.
                    if newStep == 0 && oldStep == nil { return }
                    let anchorID: String
                    switch newStep {
                    case 0: anchorID = "scoreProgress"
                    case 1: anchorID = "scoreBadges"
                    case 2: anchorID = "scoreLeaderboard"
                    default: return
                    }
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(anchorID, anchor: .top)
                    }
                }
            }
        }
        .overlay {
            if let step = tutorial.scoreTourStep, step < scoreTourSteps.count {
                let tourStep = scoreTourSteps[step]
                let frame: CGRect = {
                    switch step {
                    case 0: return progressCardsFrame
                    case 1: return badgesFrame
                    case 2: return leaderboardFrame
                    default: return .zero
                    }
                }()
                SpotlightOverlay(
                    spotlightFrame: frame,
                    step: step,
                    totalSteps: scoreTourSteps.count,
                    title: tourStep.title,
                    bodyText: tourStep.bodyText,
                    tooltipBelow: true,
                    onNext: {
                        tutorial.advanceScoreTour(totalSteps: scoreTourSteps.count, accountStore: accountStore)
                    },
                    onBack: {
                        tutorial.retreatScoreTour()
                    }
                )
            }
        }
        .onAppear { tutorial.startScoreTour(hasSeenScoreTour: accountStore.currentAccount.hasSeenScoreTour) }
        .animation(.easeInOut(duration: 0.3), value: tutorial.scoreTourStep)
    }

    private func isBadgeUnlocked(_ badge: ScoreBadge) -> Bool {
        switch badge {
        case .onARoll:
            return currentAccount.score >= 20
        case .firstStep:
            return currentAccount.interestUpdates > 0 || currentAccount.groupsCreated > 0 || !currentAccount.completedTaskPrompts.isEmpty
        case .dreamTeam:
            return individualCompleted > 0 && sharedCompleted > 0
        case .helpingHand:
            return sharedCompleted >= weeklyTarget
        case .locked:
            return false
        }
    }

    private func badgeDetails(for badge: ScoreBadge) -> (title: String, message: String)? {
        switch badge {
        case .onARoll:
            return (
                "On a Roll",
                isBadgeUnlocked(badge)
                    ? "Your score is climbing and your weekly momentum is strong."
                    : "Reach 20 points to unlock this streak badge."
            )
        case .firstStep:
            return (
                "First Step",
                isBadgeUnlocked(badge)
                    ? "You completed your first actions for the week."
                    : "Complete one personal or team action to unlock this."
            )
        case .dreamTeam:
            return (
                "Dream Team",
                isBadgeUnlocked(badge)
                    ? "Complete both your personal and shared weekly progress to earn this."
                    : "Finish at least one individual and one shared goal this week."
            )
        case .helpingHand:
            return (
                "Helping Hand",
                isBadgeUnlocked(badge)
                    ? "You finished every shared task this week. Your team couldn\u{2019}t have done it without you!"
                    : "Complete all 3 shared tasks in a week to show your team spirit."
            )
        case .locked:
            return (
                "Locked",
                "More badges will appear as your account completes more weekly activity."
            )
        }
    }

    private func effectivePoints(for group: GroupItem) -> Int {
        let matchedInterestCount = Set(currentAccount.interests).intersection(group.interests).count
        let interestBonus = matchedInterestCount * 2
        let membershipBonus = group.isJoined ? 4 : 0
        return group.points + interestBonus + membershipBonus
    }
}

private struct LeaderboardEntry: Identifiable {
    let rank: Int
    let group: GroupItem
    let points: Int
    let isCurrent: Bool

    var id: UUID { group.id }
}

private enum ScoreBadge: Hashable {
    case onARoll
    case firstStep
    case dreamTeam
    case helpingHand
    case locked
}

private struct ScoreProgressCard: View {
    let value: Int
    let total: Int
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Text("\(value)/\(total)")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.black)

            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 13, weight: .bold))
            }
            .foregroundStyle(.black)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 136)
        .background(Color(red: 0.98, green: 0.92, blue: 0.82))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color(red: 0.92, green: 0.76, blue: 0.56), lineWidth: 1.2)
        )
        .shadow(color: .black.opacity(0.14), radius: 6, x: 0, y: 4)
    }
}

private struct ScoreBadgeCallout: View {
    let title: String
    let message: String
    let backgroundColor: Color
    let textColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(textColor)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(textColor.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct ScoreBadgeIcon: View {
    let badge: ScoreBadge
    let isSelected: Bool
    let isUnlocked: Bool

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(backgroundColor)
                    .frame(width: 58, height: 58)

                if let assetName {
                    Image(assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                        .saturation(isUnlocked ? 1 : 0)
                        .opacity(isUnlocked ? 1 : 0.72)
                } else {
                    Image(systemName: "lock")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(iconColor)
                }
            }
            .overlay(
                Circle()
                    .stroke(borderColor, style: StrokeStyle(lineWidth: isSelected ? 2 : 1.2, dash: isUnlocked ? [] : [3, 3]))
            )
            .frame(width: 58, height: 58)

            Text(label)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.black.opacity(0.6))
                .multilineTextAlignment(.center)
            }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) badge\(isUnlocked ? "" : ", locked")")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var label: String {
        switch badge {
        case .onARoll: return "On a Roll"
        case .firstStep: return "First Step"
        case .dreamTeam: return "Dream Team"
        case .helpingHand: return "Helping Hand"
        case .locked: return "Locked"
        }
    }

    private var assetName: String? {
        switch badge {
        case .onARoll: return "On a Roll"
        case .firstStep: return "First Step"
        case .dreamTeam: return "Dream Team"
        case .helpingHand: return "Team Player"
        case .locked: return nil
        }
    }

    private var backgroundColor: Color {
        Self.badgeBackgroundColor(for: badge)
    }

    static func badgeBackgroundColor(for badge: ScoreBadge) -> Color {
        switch badge {
        case .onARoll:
            return Color(red: 0.89, green: 0.39, blue: 0.16)
        case .firstStep:
            return Color(red: 0.80, green: 0.93, blue: 0.83)
        case .dreamTeam:
            return Color(red: 0.95, green: 0.85, blue: 0.72)
        case .helpingHand:
            return Color(red: 0.68, green: 0.80, blue: 0.92)
        case .locked:
            return Color(red: 0.92, green: 0.92, blue: 0.92)
        }
    }

    static func badgeTextColor(for badge: ScoreBadge) -> Color {
        switch badge {
        case .onARoll:
            return .white
        default:
            return .black
        }
    }

    private var borderColor: Color {
        isUnlocked ? (isSelected ? Color.black : Color.clear) : Color.black.opacity(0.3)
    }

    private var iconColor: Color {
        isUnlocked ? .black : .black.opacity(0.65)
    }
}

private struct TeamLeaderboardRow: View {
    let entry: LeaderboardEntry
    let displayName: String

    var body: some View {
        HStack(spacing: 14) {
            Text("\(entry.rank)")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 22)

            GroupPhotoContent(group: entry.group)
            .frame(width: 42, height: 42)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(displayName)
                .font(.system(size: 17, weight: entry.isCurrent ? .semibold : .medium))
                .foregroundStyle(.black)
                .lineLimit(1)

            Spacer()

            Text("\(entry.points)")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.black)
        }
        .padding(.horizontal, 14)
        .frame(height: 60)
        .background(entry.isCurrent ? Color(red: 0.77, green: 0.90, blue: 0.79) : Color(red: 0.98, green: 0.92, blue: 0.82))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(red: 0.33, green: 0.48, blue: 0.32), lineWidth: 1.2)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(entry.rank), \(displayName), \(entry.points) points")
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

struct ChatListView: View {
    let groups: [GroupItem]
    var onLeaveGroup: ((GroupItem) -> Void)? = nil
    @Binding var pendingThreadGroupID: GroupItem.ID?

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var searchText = ""
    @State private var selectedThread: ChatThreadSummary?
    @State private var messagesByGroupID: [UUID: [ChatMessage]] = [:]
    @State private var firstChatRowFrame: CGRect = .zero

    private var chatThreads: [ChatThreadSummary] {
        groups.enumerated().map { index, group in
            let messages = messagesByGroupID[group.id] ?? []
            let latestMessage = messages.last
            return ChatThreadSummary(
                group: group,
                preview: latestMessage?.text ?? "No messages yet",
                dateLabel: latestMessage?.time ?? dateLabel(for: index),
                unreadCount: 0,
                isHighlighted: false,
                isOnline: index == 0
            )
        }
    }

    private var filteredThreads: [ChatThreadSummary] {
        guard !searchText.isEmpty else { return chatThreads }
        return chatThreads.filter {
            $0.group.name.localizedCaseInsensitiveContains(searchText) ||
            $0.preview.localizedCaseInsensitiveContains(searchText) ||
            $0.group.category.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        ZStack {
            if let thread = selectedThread {
                ChatThreadView(
                    group: thread.group,
                    messages: messagesBinding(for: thread.group),
                    onBack: { selectedThread = nil },
                    onLeaveGroup: {
                        onLeaveGroup?(thread.group)
                        selectedThread = nil
                    }
                )
                .transition(.opacity)
            } else {
                chatListContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: selectedThread?.id)
    }

    private var chatListContent: some View {
        ZStack {
            chatListBody

            if tutorial.chatTourStep == 0 {
                SpotlightOverlay(
                    spotlightFrame: firstChatRowFrame,
                    step: 0,
                    totalSteps: 4,
                    title: "Your group chats",
                    bodyText: "Every group you join has its own chat. Open a group to talk with your teammates, share updates, and see what everyone is doing.",
                    tooltipBelow: true,
                    onNext: {
                        tutorial.advanceChatTour(totalSteps: 4, accountStore: accountStore)
                        if let first = chatThreads.first {
                            selectedThread = first
                        }
                    }
                )
            }
        }
        .onAppear {
            tutorial.startChatTour(hasSeenChatTour: accountStore.currentAccount.hasSeenChatTour)
            if let pendingID = pendingThreadGroupID,
               let match = chatThreads.first(where: { $0.group.id == pendingID }) {
                selectedThread = match
                pendingThreadGroupID = nil
            }
        }
        .animation(.easeInOut(duration: 0.3), value: tutorial.chatTourStep)
    }

    private var chatListBody: some View {
        VStack(spacing: 0) {
            chatHeader
                .padding(.horizontal, 20)
                .padding(.top, 6)

            chatSearchBar
                .padding(.horizontal, 20)
                .padding(.top, 18)

            if filteredThreads.isEmpty {
                emptyState
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 14) {
                        ForEach(filteredThreads) { thread in
                            ChatRow(thread: thread)
                                .captureFrameIf(thread.id == filteredThreads.first?.id, to: $firstChatRowFrame)
                                .onTapGesture { selectedThread = thread }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .padding(.bottom, 32)
                }
            }
        }
    }

    private func messagesBinding(for group: GroupItem) -> Binding<[ChatMessage]> {
        Binding(
            get: { messagesByGroupID[group.id] ?? [] },
            set: { messagesByGroupID[group.id] = $0 }
        )
    }

    private var chatHeader: some View {
        Text("Chats")
            .font(.system(size: settings.scaled(30), weight: .semibold, design: .serif))
            .foregroundStyle(settings.titleColor)
    }

    private var chatSearchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.black.opacity(0.4))
            TextField("Search chats", text: $searchText)
                .font(.system(size: settings.scaled(16)))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: settings.scaled(50))
        .background(settings.controlFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.black.opacity(0.45), lineWidth: settings.borderLineWidth)
        )
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: settings.scaled(44)))
                .foregroundStyle(settings.secondaryTextColor)
            Text("No chats yet")
                .font(.system(size: settings.scaled(22), weight: .semibold))
                .foregroundStyle(settings.titleColor)
            Text("Join a group to start seeing group conversations here.")
                .font(.system(size: settings.scaled(15)))
                .foregroundStyle(settings.secondaryTextColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
    }

    private func dateLabel(for index: Int) -> String {
        switch index {
        case 0: return "New"
        case 1: return "New"
        case 2: return "New"
        default: return "New"
        }
    }
}

struct ChatThreadSummary: Identifiable {
    let id = UUID()
    let group: GroupItem
    let preview: String
    let dateLabel: String
    let unreadCount: Int
    let isHighlighted: Bool
    let isOnline: Bool
}

struct ChatRow: View {
    let thread: ChatThreadSummary

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack(alignment: .topTrailing) {
                GroupPhotoContent(group: thread.group)
                    .frame(width: settings.scaled(60), height: settings.scaled(60))
                    .clipShape(Circle())
                    .overlay(
                        Circle().stroke(settings.accentColor, lineWidth: 2)
                    )

                if thread.unreadCount > 0 {
                    Circle()
                        .fill(Color(red: 0.45, green: 0.78, blue: 0.48))
                        .frame(width: settings.scaled(14), height: settings.scaled(14))
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .offset(x: 2, y: -2)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(thread.group.name)
                    .font(.system(size: settings.scaled(17), weight: .bold))
                    .foregroundStyle(.black)
                    .lineLimit(2)

                Text(thread.preview)
                    .font(.system(size: settings.scaled(14)))
                    .foregroundStyle(settings.secondaryTextColor)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 10) {
                Text(thread.dateLabel)
                    .font(.system(size: settings.scaled(14), weight: .medium))
                    .foregroundStyle(.black.opacity(0.75))

                if thread.unreadCount > 0 {
                    Text("\(thread.unreadCount)")
                        .font(.system(size: settings.scaled(12), weight: .bold))
                        .foregroundStyle(.white)
                        .frame(minWidth: settings.scaled(24), minHeight: settings.scaled(24))
                        .background(settings.accentColor)
                        .clipShape(Circle())
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(thread.isHighlighted ? Color(red: 0.76, green: 0.93, blue: 0.74) : Color.clear)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(thread.group.name). \(thread.preview). \(thread.dateLabel)")
        .accessibilityHint("Open chat")
    }
}


#Preview {
    HomeView()
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
}
