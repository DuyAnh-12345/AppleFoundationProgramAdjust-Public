//
//  MyGroupsView.swift
//  AppleFoundationProgramAdjust
//
//  A simple page, opened from the profile, that lists every group the
//  person has joined as full cards, with a count at the top. If they
//  haven't joined any groups yet it shows a friendly empty message.
//  Back returns to the profile.
//

import SwiftUI

struct MyGroupsView: View {
    var groups: [GroupItem]
    var onBack: () -> Void

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        Text("\(groups.count) group\(groups.count == 1 ? "" : "s") joined")
                            .font(.system(size: settings.scaled(15), weight: .medium))
                            .foregroundStyle(settings.terracottaColor)

                        if groups.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "person.3")
                                    .font(.system(size: settings.scaled(44)))
                                    .foregroundStyle(Color.black.opacity(0.4))
                                Text("You haven't joined any groups yet")
                                    .font(.system(size: settings.scaled(16)))
                                    .foregroundStyle(settings.secondaryTextColor)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                        } else {
                            ForEach(groups) { group in
                                GroupCard(group: group)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
                    .padding(.bottom, 32)
                }
            }
        }
    }

    private var topBar: some View {
        ZStack {
            Text("My Groups")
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
}

#Preview {
    MyGroupsView(groups: GroupItem.sampleGroups.filter(\.isJoined), onBack: {})
        .environmentObject(AppSettings())
}
