//
//  GroupItem.swift
//  AppleFoundationProgramAdjust
//
//  Describes one community group in the app — its name, category
//  (e.g. Travel), how recently it was active, how many people joined,
//  whether the current user is a member, and the colours/icon used for
//  its picture placeholder. Also holds the built-in list of sample
//  groups that fills the home page until real data exists.
//

import SwiftUI

struct GroupItem: Identifiable {
    let id: UUID
    let name: String
    let category: String
    let lastActive: String
    var memberCount: Int
    var points: Int
    var isJoined: Bool
    let imageColors: [Color]
    let imageIcon: String
    var customPhoto: UIImage?
    var groupPhotoURL: String?
    var interests: [String]
    var maxMembers: Int
    var memberUIDs: [String]

    var joinedCount: Int {
        memberCount
    }

    var isAtCapacity: Bool {
        memberCount >= maxMembers
    }

    init(
        id: UUID = UUID(),
        name: String,
        category: String,
        lastActive: String,
        memberCount: Int,
        points: Int,
        isJoined: Bool,
        imageColors: [Color],
        imageIcon: String,
        customPhoto: UIImage? = nil,
        groupPhotoURL: String? = nil,
        interests: [String]? = nil,
        maxMembers: Int = 6,
        memberUIDs: [String] = []
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.lastActive = lastActive
        self.memberCount = memberCount
        self.points = points
        self.isJoined = isJoined
        self.imageColors = imageColors
        self.imageIcon = imageIcon
        self.customPhoto = customPhoto
        self.groupPhotoURL = groupPhotoURL
        self.interests = interests ?? [category]
        self.maxMembers = maxMembers
        self.memberUIDs = memberUIDs
    }
}

struct GroupPhotoContent: View {
    let group: GroupItem

    var body: some View {
        Group {
            if let photo = group.customPhoto {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
            } else if let urlString = group.groupPhotoURL,
                      let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if phase.error != nil {
                        fallback
                    } else {
                        ZStack {
                            fallback
                            ProgressView().tint(.white)
                        }
                    }
                }
            } else {
                fallback
            }
        }
    }

    private var fallback: some View {
        LinearGradient(colors: group.imageColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay(
                Image(systemName: group.imageIcon)
                    .font(.system(size: 44))
                    .foregroundStyle(.white.opacity(0.65))
            )
    }
}

extension GroupItem {
    static let sampleGroups: [GroupItem] = [
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000001")!,
            name: "Hodophiles", category: "Travel", lastActive: "3h ago",
            memberCount: 2, points: 24, isJoined: true,
            imageColors: [Color(red: 0.35, green: 0.62, blue: 0.60), Color(red: 0.55, green: 0.68, blue: 0.50)],
            imageIcon: "mountain.2.fill"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000002")!,
            name: "Desert Wanderers", category: "Travel", lastActive: "1h ago",
            memberCount: 2, points: 22, isJoined: true,
            imageColors: [Color(red: 0.76, green: 0.42, blue: 0.28), Color(red: 0.88, green: 0.62, blue: 0.42)],
            imageIcon: "sun.dust.fill"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000003")!,
            name: "Home Chefs", category: "Cooking", lastActive: "30m ago",
            memberCount: 2, points: 20, isJoined: false,
            imageColors: [Color(red: 0.85, green: 0.55, blue: 0.35), Color(red: 0.95, green: 0.78, blue: 0.55)],
            imageIcon: "fork.knife", maxMembers: 2
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000004")!,
            name: "Green Thumbs", category: "Gardening", lastActive: "5h ago",
            memberCount: 2, points: 18, isJoined: false,
            imageColors: [Color(red: 0.45, green: 0.62, blue: 0.38), Color(red: 0.68, green: 0.78, blue: 0.52)],
            imageIcon: "leaf.fill"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000005")!,
            name: "Mindful Mornings", category: "Wellness", lastActive: "2h ago",
            memberCount: 1, points: 16, isJoined: false,
            imageColors: [Color(red: 0.62, green: 0.55, blue: 0.72), Color(red: 0.85, green: 0.78, blue: 0.88)],
            imageIcon: "camera.macro"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000006")!,
            name: "Sunday Bakers", category: "Cooking", lastActive: "45m ago",
            memberCount: 2, points: 15, isJoined: false,
            imageColors: [Color(red: 0.80, green: 0.60, blue: 0.40), Color(red: 0.94, green: 0.84, blue: 0.66)],
            imageIcon: "birthday.cake"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000007")!,
            name: "Trail Blazers", category: "Travel", lastActive: "6h ago",
            memberCount: 1, points: 14, isJoined: false,
            imageColors: [Color(red: 0.30, green: 0.48, blue: 0.38), Color(red: 0.58, green: 0.72, blue: 0.55)],
            imageIcon: "figure.hiking"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000008")!,
            name: "Acoustic Jams", category: "Music", lastActive: "1h ago",
            memberCount: 2, points: 13, isJoined: false,
            imageColors: [Color(red: 0.55, green: 0.40, blue: 0.30), Color(red: 0.82, green: 0.66, blue: 0.48)],
            imageIcon: "guitars"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000009")!,
            name: "Morning Runners", category: "Sports", lastActive: "20m ago",
            memberCount: 2, points: 12, isJoined: false,
            imageColors: [Color(red: 0.36, green: 0.55, blue: 0.66), Color(red: 0.66, green: 0.80, blue: 0.85)],
            imageIcon: "figure.run"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-00000000000A")!,
            name: "Page Turners", category: "Reading", lastActive: "4h ago",
            memberCount: 1, points: 11, isJoined: false,
            imageColors: [Color(red: 0.50, green: 0.42, blue: 0.55), Color(red: 0.78, green: 0.70, blue: 0.80)],
            imageIcon: "books.vertical"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-00000000000B")!,
            name: "Shutterbugs", category: "Photography", lastActive: "2h ago",
            memberCount: 1, points: 10, isJoined: false,
            imageColors: [Color(red: 0.35, green: 0.38, blue: 0.42), Color(red: 0.68, green: 0.72, blue: 0.76)],
            imageIcon: "camera"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-00000000000C")!,
            name: "Helping Hands", category: "Faith & Community", lastActive: "1h ago",
            memberCount: 2, points: 9, isJoined: false,
            imageColors: [Color(red: 0.72, green: 0.60, blue: 0.45), Color(red: 0.90, green: 0.80, blue: 0.65)],
            imageIcon: "hands.sparkles"
        ),
        GroupItem(
            id: UUID(uuidString: "A0000001-0001-0001-0001-00000000000D")!,
            name: "City Sketchers", category: "Art", lastActive: "3h ago",
            memberCount: 1, points: 8, isJoined: false,
            imageColors: [Color(red: 0.60, green: 0.45, blue: 0.55), Color(red: 0.85, green: 0.72, blue: 0.78)],
            imageIcon: "paintpalette"
        )
    ]
}
