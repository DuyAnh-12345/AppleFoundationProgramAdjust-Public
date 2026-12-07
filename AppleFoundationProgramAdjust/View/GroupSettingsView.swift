//
//  GroupSettingsView.swift
//  AppleFoundationProgramAdjust
//
//  Settings for a specific group. Organised into sections: About This
//  Group (editable name, description, and interests), Members (member
//  list), Weekly Challenges (pace
//  picker, reminder toggle), Notifications (mute toggle), and Leave or
//  Close Group (with confirmation dialogs). Changes are kept for the
//  current session only — nothing talks to a server.
//

import PhotosUI
import FirebaseStorage
import SwiftUI

private struct GroupMemberDisplay: Identifiable {
    let uid: String
    let name: String
    var id: String { uid }
}

struct GroupSettingsView: View {
    let group: GroupItem
    var onBack: () -> Void
    var onLeaveGroup: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore

    @State private var muteGroup = false
    @State private var groupName: String
    @State private var groupDescription: String
    @State private var groupInterests: [String]

    @State private var showEditName = false
    @State private var showEditInterests = false
    @State private var showMembers = false
    @State private var showLeaveAlert = false
    @State private var showDeleteAlert = false
    @State private var showKickAlert = false
    @State private var memberToKick: GroupMemberDisplay?
    @State private var removedMemberUIDs: Set<String> = []
    @State private var firebaseMembers: [GroupMemberDisplay] = []
    @State private var hasLoadedMembers = false
    @State private var showGroupPhotoPicker = false
    @State private var groupPhotoSelection: PhotosPickerItem?
    @State private var groupPhotoPreview: UIImage?
    @State private var savedGroupPhotoURL: String?
    @State private var isSavingGroupPhoto = false
    @State private var groupPhotoError: String?
    @State private var isDeletingGroup = false
    @State private var groupDeletionError: String?


    init(group: GroupItem, onBack: @escaping () -> Void, onLeaveGroup: (() -> Void)? = nil) {
        self.group = group
        self.onBack = onBack
        self.onLeaveGroup = onLeaveGroup
        _groupName = State(initialValue: group.name)
        _groupDescription = State(initialValue: "People who love \(group.category.lowercased())")
        _groupInterests = State(initialValue: group.interests)
        _savedGroupPhotoURL = State(initialValue: group.groupPhotoURL)
    }

    private let iconGreenBG = Color(red: 0.85, green: 0.91, blue: 0.80)
    private let iconAmberBG = Color(red: 0.97, green: 0.89, blue: 0.72)
    private let iconRedBG = Color(red: 1.0, green: 0.88, blue: 0.85)
    private let destructiveRed = Color(red: 0.78, green: 0.16, blue: 0.12)
    private let chipGreenFill = Color(red: 0.87, green: 0.93, blue: 0.83)
    private let chipGreenBorder = Color(red: 0.42, green: 0.56, blue: 0.38)

    private var nameSubtitle: String {
        "\(groupName) \u{00B7} \u{201C}\(groupDescription)\u{201D}"
    }

    private var membersSubtitle: String {
        "\(displayedMemberCount) member\(displayedMemberCount == 1 ? "" : "s")"
    }

    private var displayedMemberCount: Int {
        hasLoadedMembers ? visibleMembers.count : group.memberCount
    }

    private let allInterests = ["Cooking", "Gardening", "Travel", "Wellness", "Music", "Faith & Community", "Sports", "Art", "Reading", "Photography"]

    private var currentUID: String? {
        accountStore.currentAccount.firebaseUID ?? FirebaseService.shared.currentUID
    }

    private var ownerUID: String? {
        group.memberUIDs.first ?? firebaseMembers.first?.uid
    }

    private var isCurrentUserOwner: Bool {
        guard let currentUID, let ownerUID else { return false }
        return currentUID == ownerUID
    }

    private var visibleMembers: [(uid: String, name: String, initial: String, color: Color, role: String)] {
        let memberColors = [
            Color(red: 0.11, green: 0.29, blue: 0.19),
            Color(red: 0.45, green: 0.62, blue: 0.38)
        ]

        return Array(firebaseMembers.enumerated()).compactMap { index, member in
            guard !removedMemberUIDs.contains(member.uid) else { return nil }
            let initial = member.name.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? "?"
            let role = index == 0 ? "Owner" : "Member"
            return (
                uid: member.uid,
                name: member.name,
                initial: initial,
                color: memberColors[index % memberColors.count],
                role: role
            )
        }
    }

    var body: some View {
        ZStack {
            if showEditName {
                editNameView
                    .transition(.opacity)
            } else if showEditInterests {
                editInterestsView
                    .transition(.opacity)
            } else if showMembers {
                membersView
                    .transition(.opacity)
            } else {
                settingsContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showEditName)
        .animation(.easeInOut(duration: 0.25), value: showEditInterests)
        .animation(.easeInOut(duration: 0.25), value: showMembers)
        .task(id: group.memberUIDs) {
            await loadMemberProfiles()
        }
        .photosPicker(isPresented: $showGroupPhotoPicker, selection: $groupPhotoSelection, matching: .images)
        .onChange(of: groupPhotoSelection) { _, item in
            guard let item else { return }
            Task {
                defer { groupPhotoSelection = nil }
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    groupPhotoError = "The selected photo could not be opened."
                    return
                }
                await saveGroupPhoto(image)
            }
        }
        .alert("Couldn’t save group photo", isPresented: Binding(
            get: { groupPhotoError != nil },
            set: { if !$0 { groupPhotoError = nil } }
        )) {
            Button("OK", role: .cancel) { groupPhotoError = nil }
        } message: {
            Text(groupPhotoError ?? "Please try again.")
        }
        .alert("Couldn’t delete group", isPresented: Binding(
            get: { groupDeletionError != nil },
            set: { if !$0 { groupDeletionError = nil } }
        )) {
            Button("OK", role: .cancel) { groupDeletionError = nil }
        } message: {
            Text(groupDeletionError ?? "Please try again.")
        }
    }

    private func loadMemberProfiles() async {
        var loaded: [GroupMemberDisplay] = []

        for uid in group.memberUIDs {
            if let profile = try? await FirebaseService.shared.fetchUserProfile(uid: uid) {
                loaded.append(GroupMemberDisplay(uid: uid, name: profile.name))
            } else if let localAccount = accountStore.accounts.first(where: { $0.firebaseUID == uid }) {
                loaded.append(GroupMemberDisplay(uid: uid, name: localAccount.name))
            }
        }

        // Legacy built-in groups may not have membership IDs yet. Show only
        // the signed-in member rather than substituting unrelated test names.
        if loaded.isEmpty, group.isJoined {
            let account = accountStore.currentAccount
            loaded = [GroupMemberDisplay(uid: account.firebaseUID ?? account.id.uuidString, name: account.name)]
        }

        firebaseMembers = loaded
        hasLoadedMembers = true
    }

    // MARK: - Main settings content

    private var settingsContent: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    sectionHeader("About this group")
                        .padding(.top, 24)

                    card {
                        navRow(
                            icon: "square.and.pencil", iconBG: iconGreenBG,
                            title: "Name & description",
                            subtitle: nameSubtitle,
                            action: { showEditName = true }
                        )
                        divider
                        navRow(
                            icon: "photo", iconBG: iconGreenBG,
                            title: isSavingGroupPhoto ? "Saving group photo…" : "Change group photo",
                            subtitle: savedGroupPhotoURL == nil && groupPhotoPreview == nil
                                ? "Choose a photo for this group"
                                : "Photo saved for all members",
                            action: {
                                if !isSavingGroupPhoto { showGroupPhotoPicker = true }
                            }
                        )
                        divider
                        navRow(
                            icon: "heart", iconBG: iconGreenBG,
                            title: "Group interests",
                            subtitle: groupInterests.joined(separator: ", "),
                            action: { showEditInterests = true }
                        )
                    }

                    FlowLayout(spacing: 10) {
                        ForEach(groupInterests, id: \.self) { interest in
                            Text(interest)
                                .font(.system(size: settings.scaled(15), weight: .semibold))
                                .foregroundStyle(settings.darkGreenColor)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(chipGreenFill)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(chipGreenBorder.opacity(0.6), lineWidth: settings.borderLineWidth))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 12)

                    sectionHeader("Members")
                        .padding(.top, 28)

                    card {
                        navRow(
                            icon: "person.2", iconBG: iconGreenBG,
                            title: "Manage members",
                            subtitle: membersSubtitle,
                            action: { showMembers = true }
                        )
                    }

                    sectionHeader("Notifications")
                        .padding(.top, 28)

                    card {
                        toggleRow(
                            icon: "bell.slash", iconBG: iconAmberBG,
                            title: "Mute this group",
                            subtitle: "Stop chat notifications",
                            isOn: $muteGroup
                        )
                    }

                    sectionHeader("Leave or close group")
                        .padding(.top, 28)

                    card {
                        actionRow(
                            icon: "rectangle.portrait.and.arrow.right", iconBG: iconRedBG,
                            title: "Leave group",
                            color: destructiveRed,
                            action: { showLeaveAlert = true }
                        )
                        if isCurrentUserOwner {
                            divider
                            actionRow(
                                icon: "trash", iconBG: iconRedBG,
                                title: isDeletingGroup ? "Deleting group…" : "Delete group",
                                subtitle: "Permanently deletes the group for everyone",
                                color: destructiveRed,
                                action: {
                                    if !isDeletingGroup { showDeleteAlert = true }
                                }
                            )
                        }
                    }

                    Spacer().frame(height: 40)
                }
                .padding(.horizontal, 22)
            }
        }
        .background(
            LinearGradient(colors: settings.backgroundGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        )
        .alert("Are you sure?", isPresented: $showLeaveAlert) {
            Button("Leave group", role: .destructive) { onLeaveGroup?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("If you leave the group all the chat history will be lost along with your photos.")
        }
        .alert("Are you sure?", isPresented: $showDeleteAlert) {
            Button("Delete group", role: .destructive) {
                Task { await deleteGroup() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently delete the group and all its content. This cannot be undone.")
        }
    }

    private func deleteGroup() async {
        guard isCurrentUserOwner else {
            groupDeletionError = "Only the group owner can delete this group."
            return
        }

        isDeletingGroup = true
        do {
            try await FirebaseService.shared.deleteGroup(
                groupID: group.id.uuidString,
                legacyOwnerUID: ownerUID
            )
            onLeaveGroup?()
        } catch {
            groupDeletionError = error.localizedDescription
        }
        isDeletingGroup = false
    }

    private func saveGroupPhoto(_ image: UIImage) async {
        guard FirebaseService.shared.currentUID != nil else {
            groupPhotoError = "Sign in before changing the group photo."
            return
        }

        isSavingGroupPhoto = true
        groupPhotoPreview = image
        do {
            let url = try await FirebaseService.shared.uploadGroupPhoto(
                groupID: group.id.uuidString,
                image: image
            )
            savedGroupPhotoURL = url.absoluteString
        } catch {
            groupPhotoPreview = nil
            if let storageError = error as NSError?,
               storageError.domain == StorageErrorDomain,
               storageError.code == StorageErrorCode.unauthorized.rawValue {
                groupPhotoError = "Firebase Storage denied the upload. Publish the group-images Storage rule, then try again."
            } else {
                groupPhotoError = error.localizedDescription
            }
        }
        isSavingGroupPhoto = false
    }

    // MARK: - Edit Name & Description

    @State private var editingName = ""
    @State private var editingDescription = ""

    private var editNameView: some View {
        VStack(spacing: 0) {
            subPageBar(title: "Name & description") { showEditName = false }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    fieldLabel("Group Name")
                        .padding(.top, 28)

                    TextField("Group name", text: $editingName)
                        .font(.system(size: settings.scaled(16)))
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .background(settings.cardFillColor)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(settings.extraContrast ? .black : Color(red: 0.85, green: 0.72, blue: 0.55), lineWidth: settings.borderLineWidth)
                        )
                        .padding(.top, 10)

                    fieldLabel("Description")
                        .padding(.top, 24)

                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $editingDescription)
                            .font(.system(size: settings.scaled(16)))
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                        if editingDescription.isEmpty {
                            Text("Describe your group...")
                                .font(.system(size: settings.scaled(16)))
                                .foregroundStyle(settings.secondaryTextColor)
                                .padding(.horizontal, 16)
                                .padding(.top, 16)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: 140)
                    .background(settings.cardFillColor)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(settings.extraContrast ? .black : Color(red: 0.85, green: 0.72, blue: 0.55), lineWidth: settings.borderLineWidth)
                    )
                    .padding(.top, 10)

                    Button {
                        groupName = editingName.trimmingCharacters(in: .whitespaces).isEmpty ? groupName : editingName.trimmingCharacters(in: .whitespaces)
                        if !editingDescription.trimmingCharacters(in: .whitespaces).isEmpty {
                            groupDescription = editingDescription.trimmingCharacters(in: .whitespaces)
                        }
                        showEditName = false
                    } label: {
                        Text("Save")
                            .font(.system(size: settings.scaled(18), weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(settings.darkGreenColor)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 32)
                }
                .padding(.horizontal, 24)
            }
        }
        .background(
            LinearGradient(colors: settings.backgroundGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        )
        .onAppear {
            editingName = groupName
            editingDescription = groupDescription
        }
    }

    // MARK: - Edit Interests

    @State private var selectedInterests: Set<String> = []

    private var editInterestsView: some View {
        VStack(spacing: 0) {
            subPageBar(title: "Group interests") { showEditInterests = false }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Choose which interests this group is about. You can select up to 4.")
                        .font(.system(size: settings.scaled(15)))
                        .foregroundStyle(settings.secondaryTextColor)
                        .padding(.top, 20)

                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(allInterests, id: \.self) { interest in
                            interestChip(interest)
                        }
                    }
                    .padding(.top, 18)

                    Button {
                        groupInterests = allInterests.filter { selectedInterests.contains($0) }
                        showEditInterests = false
                    } label: {
                        Text("Save interests")
                            .font(.system(size: settings.scaled(18), weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(selectedInterests.isEmpty ? settings.darkGreenColor.opacity(0.4) : settings.darkGreenColor)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedInterests.isEmpty)
                    .padding(.top, 28)
                }
                .padding(.horizontal, 24)
            }
        }
        .background(
            LinearGradient(colors: settings.backgroundGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        )
        .onAppear {
            selectedInterests = Set(groupInterests)
        }
    }

    private func interestChip(_ interest: String) -> some View {
        let isSelected = selectedInterests.contains(interest)
        return Button {
            if isSelected {
                selectedInterests.remove(interest)
            } else if selectedInterests.count < 4 {
                selectedInterests.insert(interest)
            }
        } label: {
            Text(interest)
                .font(.system(size: settings.scaled(16), weight: .medium))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(isSelected ? chipGreenFill : settings.cardFillColor)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(isSelected ? chipGreenBorder : (settings.extraContrast ? .black : Color(red: 0.85, green: 0.72, blue: 0.55)), lineWidth: settings.borderLineWidth)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Manage Members

    private var membersView: some View {
        VStack(spacing: 0) {
            subPageBar(title: "Members") { showMembers = false }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    Text("\(displayedMemberCount) member\(displayedMemberCount == 1 ? "" : "s")")
                        .font(.system(size: settings.scaled(15), weight: .medium))
                        .foregroundStyle(settings.secondaryTextColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 20)
                        .padding(.bottom, 14)

                    card {
                        ForEach(Array(visibleMembers.enumerated()), id: \.offset) { index, member in
                            memberRow(uid: member.uid, name: member.name, initial: member.initial, color: member.color, role: member.role)
                            if index < visibleMembers.count - 1 {
                                Divider().padding(.leading, 74)
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 32)
            }
        }
        .background(
            LinearGradient(colors: settings.backgroundGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        )
        .alert("Remove member?", isPresented: $showKickAlert) {
            Button("Remove", role: .destructive) {
                removeSelectedMember()
            }
            Button("Cancel", role: .cancel) {
                memberToKick = nil
            }
        } message: {
            if let member = memberToKick {
                Text("\(member.name) will be removed from the group and will no longer be able to see messages or tasks.")
            }
        }
    }

    private func removeSelectedMember() {
        guard isCurrentUserOwner,
              let ownerUID,
              let member = memberToKick,
              member.uid != ownerUID else {
            memberToKick = nil
            return
        }

        Task {
            let removed = (try? await FirebaseService.shared.removeGroupMember(
                groupID: group.id.uuidString,
                memberUID: member.uid,
                requestedBy: ownerUID
            )) ?? false

            if removed {
                withAnimation(.easeInOut(duration: 0.25)) {
                    removedMemberUIDs.formUnion([member.uid])
                }
            }
            memberToKick = nil
        }
    }

    private func memberRow(uid: String, name: String, initial: String, color: Color, role: String) -> some View {
        HStack(spacing: 14) {
            Circle()
                .fill(color)
                .frame(width: 44, height: 44)
                .overlay(
                    Text(initial)
                        .font(.system(size: settings.scaled(19), weight: .semibold))
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(size: settings.scaled(17), weight: .bold))
                    .foregroundStyle(.black)
                Text(role)
                    .font(.system(size: settings.scaled(14)))
                    .foregroundStyle(settings.secondaryTextColor)
            }

            Spacer()

            if role == "Owner" {
                Text("Owner")
                    .font(.system(size: settings.scaled(13), weight: .semibold))
                    .foregroundStyle(settings.darkGreenColor)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(chipGreenFill)
                    .clipShape(Capsule())
            } else if isCurrentUserOwner {
                Button {
                    memberToKick = GroupMemberDisplay(uid: uid, name: name)
                    showKickAlert = true
                } label: {
                    Text("Remove")
                        .font(.system(size: settings.scaled(13), weight: .semibold))
                        .foregroundStyle(destructiveRed)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(iconRedBG)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Top bar

    private var topBar: some View {
        ZStack {
            Text("Group\nsettings")
                .font(.system(size: settings.scaled(26), weight: .semibold, design: .serif))
                .foregroundStyle(settings.titleColor)
                .multilineTextAlignment(.center)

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
        .background(settings.controlFillColor)
    }

    private func subPageBar(title: String, onBack: @escaping () -> Void) -> some View {
        ZStack {
            Text(title)
                .font(.system(size: settings.scaled(22), weight: .bold))
                .foregroundStyle(.black)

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
        .background(settings.controlFillColor)
    }

    // MARK: - Reusable pieces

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

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: settings.scaled(17), weight: .semibold))
            .foregroundStyle(.black)
    }

    private func navRow(icon: String, iconBG: Color, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button { action() } label: {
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

    private func actionRow(icon: String, iconBG: Color, title: String, subtitle: String? = nil, color: Color, action: @escaping () -> Void) -> some View {
        Button { action() } label: {
            HStack(spacing: 14) {
                iconTile(icon, bg: iconBG)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: settings.scaled(17), weight: .bold))
                        .foregroundStyle(color)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: settings.scaled(14)))
                            .foregroundStyle(settings.secondaryTextColor)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    GroupSettingsView(group: GroupItem.sampleGroups[0], onBack: {})
        .environmentObject(AppSettings())
}
