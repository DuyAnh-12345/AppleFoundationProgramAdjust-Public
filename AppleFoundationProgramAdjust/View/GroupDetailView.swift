//
//  GroupDetailView.swift
//  AppleFoundationProgramAdjust
//
//  The page shown when someone taps "View" on a group. It shows the group's
//  picture, a Join / Leave button, the group name, three quick stats
//  (members, points and rank), the group's interests, and a short "about"
//  description. Back returns to the group list; the bottom tab bar stays
//  visible. Joining here updates the person's Your Groups list.
//

import SwiftUI

struct GroupDetailView: View {
    @Binding var group: GroupItem
    let allGroups: [GroupItem]
    var onBack: () -> Void
    var onGoToChat: (GroupItem) -> Void = { _ in }
    var onMembershipChange: (GroupItem, Bool) -> Void = { _, _ in }

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @State private var showSettings = false

    private let chipGreen = Color(red: 0.51, green: 0.64, blue: 0.42)
    private let groupJoinPointBonus = 3

    // MARK: - Display values derived from the group

    private var currentAccount: TestAccount {
        accountStore.currentAccount
    }

    private var displayedGroups: [GroupItem] {
        allGroups.map { existingGroup in
            existingGroup.id == group.id ? group : existingGroup
        }
    }

    private var members: Int { group.memberCount }
    private var points: Int { effectivePoints(for: group) }
    private var rank: Int {
        displayedGroups.filter { effectivePoints(for: $0) > points }.count + 1
    }
    private var interests: [String] { group.interests }
    private var about: String {
        "The \(group.name) group brings together people who love \(group.category.lowercased()). Join to meet members, swap tips, and take part in regular activities and meet-ups."
    }

    var body: some View {
        ZStack {
            if showSettings {
                GroupSettingsView(
                    group: group,
                    onBack: { showSettings = false },
                    onLeaveGroup: {
                        if group.isJoined {
                            group.isJoined = false
                            group.memberCount = max(0, group.memberCount - 1)
                            group.points = max(0, group.points - groupJoinPointBonus)
                            onMembershipChange(group, false)
                        }
                        showSettings = false
                    }
                )
                .transition(.opacity)
            } else {
                groupDetailContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showSettings)
    }

    private var groupDetailContent: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    groupImage
                        .padding(.top, 16)

                    joinButton
                        .padding(.top, 22)

                    Text(group.name)
                        .font(.system(size: settings.scaled(34), weight: .bold, design: .serif))
                        .foregroundStyle(settings.titleColor)
                        .padding(.top, 20)

                    if group.isJoined {
                        membershipBanner
                            .padding(.top, 14)
                    }

                    statTiles
                        .padding(.top, 18)

                    Text("Interests")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.top, 24)

                    FlowLayout(spacing: 12) {
                        ForEach(interests, id: \.self) { interest in
                            interestChip(interest)
                        }
                    }
                    .padding(.top, 12)

                    Text("About this group")
                        .font(.system(size: settings.scaled(18), weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.top, 26)

                    Text(about)
                        .font(.system(size: settings.scaled(15)))
                        .foregroundStyle(settings.secondaryTextColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    // MARK: - Pieces

    private var topBar: some View {
        ZStack {
            Text("Group")
                .font(.system(size: settings.scaled(22), weight: .bold))
                .foregroundStyle(.black)

            HStack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: settings.scaled(20), weight: .semibold))
                        Text("Back")
                            .font(.system(size: settings.scaled(20), weight: .medium))
                    }
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                Spacer()
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: settings.scaled(22), weight: .medium))
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Group settings")
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 52)
        .background(settings.controlFillColor)
    }

    private var groupImage: some View {
        GroupPhotoContent(group: group)
        .frame(height: 210)
        .frame(maxWidth: .infinity)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
        )
        .accessibilityLabel("\(group.name) group image")
    }

    @ViewBuilder
    private var joinButton: some View {
        if group.isJoined {
            Button {
                onGoToChat(group)
            } label: {
                Text("Go to chat")
                    .font(.system(size: settings.scaled(18), weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(settings.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Go to chat")
            .accessibilityHint("Open this group's chat")
        } else if group.isAtCapacity {
            Text("Maximum members joined")
                .font(.system(size: settings.scaled(17), weight: .semibold))
                .foregroundStyle(settings.secondaryTextColor)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(settings.mutedFillColor)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Maximum members joined")
                .accessibilityHint("This group is full and isn't accepting new members")
        } else {
            Button {
                group.isJoined = true
                group.memberCount += 1
                group.points += groupJoinPointBonus
                onMembershipChange(group, true)
            } label: {
                Text("Join Group")
                    .font(.system(size: settings.scaled(18), weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(settings.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Join Group")
            .accessibilityHint("Join this group")
        }
    }

    private var membershipBanner: some View {
        Text("You are already a member of this group")
            .font(.system(size: settings.scaled(14), weight: .medium))
            .foregroundStyle(settings.secondaryTextColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(settings.mutedFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var statTiles: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Group Activity")
                .font(.system(size: settings.scaled(16), weight: .semibold))
                .foregroundStyle(.black)

            HStack(spacing: 0) {
                statColumn(icon: "person.3.fill", value: "\(members)", label: "members")
                Divider().frame(height: 56)
                statColumn(icon: "star.circle.fill", value: "\(points)", label: "points")
                Divider().frame(height: 56)
                statColumn(icon: "medal.fill", value: "#\(rank)", label: "rank")
            }
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
            .background(settings.cardFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
            )
            .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
        }
    }

    private func statColumn(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: settings.scaled(22), weight: .medium))
                .foregroundStyle(.black)
                .accessibilityHidden(true)
            Text(value)
                .font(.system(size: settings.scaled(20), weight: .bold))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: settings.scaled(14)))
                .foregroundStyle(settings.secondaryTextColor)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }

    private func effectivePoints(for group: GroupItem) -> Int {
        let matchedInterestCount = Set(currentAccount.interests).intersection(group.interests).count
        let interestBonus = matchedInterestCount * 2
        let membershipBonus = group.isJoined ? 4 : 0
        return group.points + interestBonus + membershipBonus
    }

    private func interestChip(_ interest: String) -> some View {
        Text(interest)
            .font(.system(size: settings.scaled(16), weight: .semibold))
            .foregroundStyle(settings.extraContrast ? .black : Color(red: 0.13, green: 0.24, blue: 0.13))
            .padding(.horizontal, 22)
            .frame(height: 48)
            .background(chipGreen)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
            )
    }
}

#Preview {
    GroupDetailView(
        group: .constant(GroupItem.sampleGroups[0]),
        allGroups: GroupItem.sampleGroups,
        onBack: {}
    )
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
}
