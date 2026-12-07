//
//  InvitationsView.swift
//  AppleFoundationProgramAdjust
//
//  The invitations page, reached from Profile. Two tabs: "Invited you"
//  shows cards for group invitations the user received (with accept /
//  decline buttons), and "Sent by you" lists people the user invited,
//  grouped by group name, each with a Pending / Joined / Declined badge.
//  An "Invite a friend" row at the top of the sent tab offers sharing.
//  All data here is sample — nothing talks to a server.
//

import SwiftUI

// MARK: - Data models

enum InviteStatus: String {
    case pending = "Pending"
    case joined = "Joined"
    case declined = "Declined"
}

struct ReceivedInvitation: Identifiable {
    let id = UUID()
    let senderName: String
    let senderInitial: String
    let senderColor: Color
    let groupName: String
    let groupDescription: String
    let interest: String
    let memberCount: Int
    let expiresInDays: Int
}

struct SentInvitePerson: Identifiable {
    let id = UUID()
    let name: String
    let initial: String
    let avatarColor: Color
    let timeInfo: String
    let status: InviteStatus
}

struct SentInviteGroup: Identifiable {
    let id = UUID()
    let groupName: String
    let people: [SentInvitePerson]
}

// MARK: - View

struct InvitationsView: View {
    var onBack: () -> Void

    @EnvironmentObject private var settings: AppSettings
    @State private var showSentTab = false
    @State private var receivedInvitations = Self.sampleReceived
    @State private var sentGroups = Self.sampleSent

    private var receivedCount: Int { receivedInvitations.count }
    private var sentCount: Int { sentGroups.flatMap(\.people).count }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            segmentedToggle
                .padding(.horizontal, 24)
                .padding(.top, 16)

            ScrollView(showsIndicators: false) {
                if showSentTab {
                    sentContent
                } else {
                    receivedContent
                }
            }
            .padding(.top, 16)
        }
        .background(
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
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

            Text("Invitations")
                .font(.system(size: settings.scaled(28), weight: .semibold, design: .serif))
                .foregroundStyle(settings.titleColor)

            Spacer()

            Color.clear.frame(width: 70, height: 1)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
    }

    // MARK: - Segmented toggle

    private var segmentedToggle: some View {
        HStack(spacing: 0) {
            segmentButton("Invited you", count: receivedCount, active: !showSentTab) {
                showSentTab = false
            }
            segmentButton("Sent by you", count: sentCount, active: showSentTab) {
                showSentTab = true
            }
        }
        .padding(4)
        .background(settings.cardFillColor)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth))
    }

    private func segmentButton(_ title: String, count: Int, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: settings.scaled(15), weight: .semibold))
                    .foregroundStyle(active ? .white : settings.secondaryTextColor)

                Text("\(count)")
                    .font(.system(size: settings.scaled(13), weight: .bold))
                    .foregroundStyle(active ? settings.darkGreenColor : .white)
                    .frame(width: 24, height: 24)
                    .background(active ? Color.white : settings.darkGreenColor)
                    .clipShape(Circle())
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(active ? settings.darkGreenColor : Color.clear)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count)")
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }

    // MARK: - Received invitations tab

    private var receivedContent: some View {
        LazyVStack(spacing: 18) {
            ForEach(receivedInvitations) { invite in
                receivedCard(invite)
            }

            if receivedInvitations.isEmpty {
                emptyState(icon: "envelope.open", message: "No pending invitations")
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 28)
    }

    private func receivedCard(_ invite: ReceivedInvitation) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(invite.senderColor)
                    .frame(width: 50, height: 50)
                    .overlay(
                        Image(systemName: "leaf.fill")
                            .font(.system(size: settings.scaled(20)))
                            .foregroundStyle(.white.opacity(0.9))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 0) {
                        Text(invite.senderName)
                            .font(.system(size: settings.scaled(16), weight: .bold))
                        Text(" invited you to join")
                            .font(.system(size: settings.scaled(16)))
                    }
                    .foregroundStyle(.black)

                    Text(invite.groupName)
                        .font(.system(size: settings.scaled(20), weight: .bold))
                        .foregroundStyle(.black)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            Text("\"\(invite.groupDescription)\"")
                .font(.system(size: settings.scaled(15)))
                .foregroundStyle(settings.secondaryTextColor)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.top, 12)

            HStack(spacing: 10) {
                chipPill(invite.interest, color: settings.darkGreenColor, bg: Color(red: 0.87, green: 0.93, blue: 0.83))
                chipPill("\(invite.memberCount) members", color: settings.secondaryTextColor, bg: settings.mutedFillColor)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            HStack(spacing: 12) {
                Button {
                    withAnimation {
                        receivedInvitations.removeAll { $0.id == invite.id }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                            .font(.system(size: settings.scaled(14), weight: .semibold))
                        Text("Decline")
                            .font(.system(size: settings.scaled(16), weight: .semibold))
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(settings.controlFillColor)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(settings.extraContrast ? .black : settings.accentBorderColor, lineWidth: settings.borderLineWidth)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation {
                        receivedInvitations.removeAll { $0.id == invite.id }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.system(size: settings.scaled(14), weight: .bold))
                        Text("Accept &\njoin")
                            .font(.system(size: settings.scaled(16), weight: .semibold))
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(settings.darkGreenColor)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            Text("Invitation expires in \(invite.expiresInDays) days")
                .font(.system(size: settings.scaled(14), weight: .medium))
                .foregroundStyle(settings.accentColor)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 14)
        }
        .background(settings.cardFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(settings.accentColor)
                    .frame(width: 5)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
        )
        .shadow(color: .black.opacity(0.08), radius: 5, x: 0, y: 3)
    }

    private func chipPill(_ text: String, color: Color, bg: Color) -> some View {
        Text(text)
            .font(.system(size: settings.scaled(14), weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(bg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth))
    }

    // MARK: - Sent invitations tab

    private var sentContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            inviteFriendRow
                .padding(.horizontal, 24)

            ForEach(sentGroups) { group in
                Text(group.groupName.uppercased())
                    .font(.system(size: settings.scaled(14), weight: .semibold))
                    .kerning(1.4)
                    .foregroundStyle(settings.secondaryTextColor)
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 10)

                VStack(spacing: 0) {
                    ForEach(Array(group.people.enumerated()), id: \.element.id) { index, person in
                        sentPersonRow(person)
                        if index < group.people.count - 1 {
                            Divider().padding(.leading, 74)
                        }
                    }
                }
                .background(settings.cardFillColor)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
                )
                .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 3)
                .padding(.horizontal, 24)
            }

            Spacer().frame(height: 28)
        }
    }

    private var inviteFriendRow: some View {
        Button {} label: {
            HStack(spacing: 14) {
                Circle()
                    .fill(Color(red: 0.85, green: 0.93, blue: 0.82))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: settings.scaled(20), weight: .semibold))
                            .foregroundStyle(settings.darkGreenColor)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text("Invite a friend")
                        .font(.system(size: settings.scaled(17), weight: .bold))
                        .foregroundStyle(.black)
                    Text("Share a link by text, email, or WhatsApp")
                        .font(.system(size: settings.scaled(14)))
                        .foregroundStyle(settings.secondaryTextColor)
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
        .background(settings.cardFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth)
        )
        .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 3)
    }

    private func sentPersonRow(_ person: SentInvitePerson) -> some View {
        HStack(spacing: 14) {
            Circle()
                .fill(person.avatarColor)
                .frame(width: 44, height: 44)
                .overlay(
                    Text(person.initial)
                        .font(.system(size: settings.scaled(19), weight: .semibold))
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(person.name)
                    .font(.system(size: settings.scaled(17), weight: .bold))
                    .foregroundStyle(.black)
                Text(person.timeInfo)
                    .font(.system(size: settings.scaled(14)))
                    .foregroundStyle(settings.secondaryTextColor)
            }

            Spacer()

            statusBadge(person.status)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func statusBadge(_ status: InviteStatus) -> some View {
        let (textColor, bgColor): (Color, Color) = {
            switch status {
            case .pending:
                return (Color(red: 0.78, green: 0.36, blue: 0.08), Color(red: 1.0, green: 0.92, blue: 0.82))
            case .joined:
                return (Color(red: 0.15, green: 0.45, blue: 0.22), Color(red: 0.85, green: 0.94, blue: 0.85))
            case .declined:
                return (Color(red: 0.72, green: 0.14, blue: 0.10), Color(red: 1.0, green: 0.90, blue: 0.88))
            }
        }()

        return Text(status.rawValue)
            .font(.system(size: settings.scaled(14), weight: .semibold))
            .foregroundStyle(textColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(bgColor)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(settings.extraContrast ? .black : Color.clear, lineWidth: settings.borderLineWidth))
            .accessibilityLabel("Status: \(status.rawValue)")
    }

    // MARK: - Empty state

    private func emptyState(icon: String, message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: settings.scaled(44)))
                .foregroundStyle(settings.secondaryTextColor)
            Text(message)
                .font(.system(size: settings.scaled(18), weight: .semibold))
                .foregroundStyle(settings.secondaryTextColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    // MARK: - Sample data

    static let sampleReceived: [ReceivedInvitation] = [
        ReceivedInvitation(
            senderName: "Margaret Doyle",
            senderInitial: "M",
            senderColor: Color(red: 0.45, green: 0.62, blue: 0.38),
            groupName: "Garden Gnomes",
            groupDescription: "We swap tips on growing veggies and flowers, and share a photo of our garden every Sunday. Would love to have you!",
            interest: "Gardening",
            memberCount: 6,
            expiresInDays: 5
        )
    ]

    static let sampleSent: [SentInviteGroup] = [
        SentInviteGroup(
            groupName: "Hodophiles",
            people: [
                SentInvitePerson(name: "Ken Ashford", initial: "K", avatarColor: Color(red: 0.45, green: 0.62, blue: 0.38), timeInfo: "Invited 2 days ago", status: .pending),
                SentInvitePerson(name: "June Whitfield", initial: "J", avatarColor: Color(red: 0.88, green: 0.52, blue: 0.28), timeInfo: "Joined last week", status: .joined)
            ]
        ),
        SentInviteGroup(
            groupName: "Garden Gnomes",
            people: [
                SentInvitePerson(name: "Robert Kim", initial: "R", avatarColor: Color(red: 0.55, green: 0.48, blue: 0.38), timeInfo: "Declined the invite", status: .declined)
            ]
        )
    ]
}

#Preview {
    InvitationsView(onBack: {})
        .environmentObject(AppSettings())
}
