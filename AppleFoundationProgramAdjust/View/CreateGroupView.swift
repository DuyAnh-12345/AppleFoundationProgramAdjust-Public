//
//  CreateGroupView.swift
//  AppleFoundationProgramAdjust
//
//  The form for starting a new group: a name, a description, which
//  interests the group is about, and how many members it should have.
//  The Create button stays greyed out until a name and at least one
//  interest are filled in; once tapped, the new group appears at the top
//  of "Your Groups" on the home page. Back returns without creating
//  anything.
//

import PhotosUI
import SwiftUI

struct CreateGroupView: View {
    var onBack: () -> Void
    var onCreate: (GroupItem) -> Void
    var onTourFinished: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var groupName = ""
    @State private var groupDescription = ""
    @State private var selectedInterests: Set<String> = []
    @State private var members: [String] = []
    @State private var newMemberName = ""
    @State private var groupPhoto: UIImage?
    @State private var showPhotoPicker = false
    @State private var photoSelection: PhotosPickerItem?
    @State private var photoFrame: CGRect = .zero
    @State private var nameFrame: CGRect = .zero
    @State private var interestsFrame: CGRect = .zero
    @State private var membersFrame: CGRect = .zero

    private let tanBorder = Color(red: 0.85, green: 0.72, blue: 0.55)
    private let chipGreen = Color(red: 0.51, green: 0.64, blue: 0.42)
    private let stepperGreen = Color(red: 0.42, green: 0.55, blue: 0.34)

    private let createGroupTourSteps: [TutorialStep] = [
        TutorialStep(
            title: "Add a photo",
            bodyText: "Give your group a picture so it's easy to spot in the group list.",
            position: .center
        ),
        TutorialStep(
            title: "Name & describe it",
            bodyText: "Give your group a name and a short description so others know what it's about.",
            position: .center
        ),
        TutorialStep(
            title: "Choose interests",
            bodyText: "Pick what your group is about. Only the first interest you select is shown on its card.",
            position: .center
        ),
        TutorialStep(
            title: "Invite members",
            bodyText: "Add people by name or email now, or invite them later from the group's settings.",
            position: .center
        ),
    ]

    private var interests: [String] {
        let saved = settings.savedInterests
        return saved.isEmpty ? Interest.all.map(\.name) : saved
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            photoArea
                                .captureFrame(to: $photoFrame)
                                .padding(.top, 20)
                                .id("createGroupPhoto")

                            VStack(alignment: .leading, spacing: 0) {
                                fieldLabel("Group Name")

                                TextField("Enter group name", text: $groupName)
                                    .font(.system(size: settings.scaled(16)))
                                    .padding(.horizontal, 16)
                                    .frame(height: 52)
                                    .background(settings.cardFillColor)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(settings.extraContrast ? .black : tanBorder, lineWidth: settings.borderLineWidth)
                                    )
                                    .padding(.top, 10)

                                fieldLabel("Description")
                                    .padding(.top, 24)

                                ZStack(alignment: .topLeading) {
                                    TextEditor(text: $groupDescription)
                                        .font(.system(size: settings.scaled(16)))
                                        .scrollContentBackground(.hidden)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                    if groupDescription.isEmpty {
                                        Text("Tell people more about your group...")
                                            .font(.system(size: settings.scaled(16)))
                                            .foregroundStyle(Color.black.opacity(0.3))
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
                                        .stroke(settings.extraContrast ? .black : tanBorder, lineWidth: settings.borderLineWidth)
                                )
                                .padding(.top, 10)
                            }
                            .captureFrame(to: $nameFrame)
                            .padding(.top, 24)
                            .id("createGroupName")

                            VStack(alignment: .leading, spacing: 0) {
                                fieldLabel("Choose interests")

                                Text("Only your first selected interest will be displayed.")
                                    .font(.system(size: settings.scaled(14)))
                                    .foregroundStyle(settings.secondaryTextColor)
                                    .padding(.top, 4)

                                LazyVGrid(
                                    columns: [
                                        GridItem(.flexible(), spacing: 14),
                                        GridItem(.flexible(), spacing: 14)
                                    ],
                                    spacing: 14
                                ) {
                                    ForEach(interests, id: \.self) { interest in
                                        interestChip(interest)
                                    }
                                }
                                .padding(.top, 12)
                            }
                            .captureFrame(to: $interestsFrame)
                            .padding(.top, 24)
                            .id("createGroupInterests")

                            VStack(alignment: .leading, spacing: 0) {
                                fieldLabel("Add members")

                                addMemberField
                                    .padding(.top, 10)

                                if !members.isEmpty {
                                    membersList
                                        .padding(.top, 12)
                                }
                            }
                            .captureFrame(to: $membersFrame)
                            .padding(.top, 24)
                            .id("createGroupMembers")

                            Button {
                                createGroup()
                            } label: {
                                Text("Create Group")
                                    .font(.system(size: settings.scaled(18), weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 54)
                                    .background(settings.accentColor.opacity(canCreate ? 1 : 0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
                                    .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 4)
                            }
                            .buttonStyle(.plain)
                            .disabled(!canCreate)
                            .accessibilityLabel("Create Group")
                            .accessibilityHint(canCreate ? "Creates a new group with the entered details" : "Enter a group name and select at least one interest")
                            .padding(.top, 32)
                            .padding(.bottom, 24)

                            if tutorial.createGroupTourStep != nil {
                                GeometryReader { proxy in
                                    Color.clear
                                        .frame(height: proxy.size.height * 0.6)
                                }
                                .frame(height: 240)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                    .onChange(of: tutorial.createGroupTourStep) { oldStep, newStep in
                        guard let newStep else { return }
                        if newStep == 0 && oldStep == nil { return }
                        let anchorID: String
                        switch newStep {
                        case 0: anchorID = "createGroupPhoto"
                        case 1: anchorID = "createGroupName"
                        case 2: anchorID = "createGroupInterests"
                        case 3: anchorID = "createGroupMembers"
                        default: return
                        }
                        withAnimation(.easeInOut(duration: 0.3)) {
                            proxy.scrollTo(anchorID, anchor: .top)
                        }
                    }
                }
            }

            if let step = tutorial.createGroupTourStep, step < createGroupTourSteps.count {
                let tourStep = createGroupTourSteps[step]
                let frame: CGRect = {
                    switch step {
                    case 0: return photoFrame
                    case 1: return nameFrame
                    case 2: return interestsFrame
                    case 3: return membersFrame
                    default: return .zero
                    }
                }()
                SpotlightOverlay(
                    spotlightFrame: frame,
                    step: step,
                    totalSteps: createGroupTourSteps.count,
                    title: tourStep.title,
                    bodyText: tourStep.bodyText,
                    tooltipBelow: true,
                    onNext: {
                        let wasLastStep = step + 1 >= createGroupTourSteps.count
                        tutorial.advanceCreateGroupTour(totalSteps: createGroupTourSteps.count, accountStore: accountStore)
                        if wasLastStep {
                            onTourFinished?()
                        }
                    },
                    onBack: {
                        tutorial.retreatCreateGroupTour()
                    }
                )
            }
        }
        .onAppear { tutorial.startCreateGroupTour(hasSeenCreateGroupTour: accountStore.currentAccount.hasSeenCreateGroupTour) }
        .animation(.easeInOut(duration: 0.3), value: tutorial.createGroupTourStep)
    }

    private var canCreate: Bool {
        !groupName.trimmingCharacters(in: .whitespaces).isEmpty && !selectedInterests.isEmpty
    }

    private var topBar: some View {
        ZStack {
            settings.controlFillColor

            Text("Create Group")
                .font(.system(size: settings.scaled(22), weight: .bold))
                .foregroundStyle(.black)

            HStack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: settings.scaled(20), weight: .medium))
                            .foregroundStyle(.black)
                        Text("Back")
                            .font(.system(size: settings.scaled(20)))
                            .foregroundStyle(settings.secondaryTextColor)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
                .accessibilityHint("Return without creating a group")
                Spacer()
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 52)
    }

    private var photoArea: some View {
        ZStack(alignment: .bottomTrailing) {
            if let photo = groupPhoto {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                settings.extraContrast ? .black : settings.accentBorderColor,
                                style: StrokeStyle(lineWidth: settings.borderLineWidth, dash: [8, 6])
                            )
                    )
                    .overlay(
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: settings.scaled(36)))
                            .foregroundStyle(settings.secondaryTextColor)
                    )
            }

            Button {
                showPhotoPicker = true
            } label: {
                Circle()
                    .fill(settings.controlFillColor)
                    .frame(width: 40, height: 40)
                    .overlay(
                        Image(systemName: "camera")
                            .font(.system(size: settings.scaled(17), weight: .medium))
                            .foregroundStyle(.black)
                    )
                    .overlay(Circle().stroke(.black, lineWidth: settings.borderLineWidth))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Change group photo")
            .padding(10)
        }
        .contentShape(Rectangle())
        .onTapGesture { showPhotoPicker = true }
        .accessibilityLabel(groupPhoto == nil ? "Add group photo" : "Group photo added")
        .accessibilityHint("Tap to choose a photo from your library")
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoSelection, matching: .images)
        .onChange(of: photoSelection) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    groupPhoto = image
                }
                photoSelection = nil
            }
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: settings.scaled(19), weight: .semibold))
            .foregroundStyle(.black)
    }

    private func interestChip(_ interest: String) -> some View {
        let isSelected = selectedInterests.contains(interest)
        return Button {
            if isSelected {
                selectedInterests.remove(interest)
            } else {
                selectedInterests.insert(interest)
            }
        } label: {
            Text(interest)
                .font(.system(size: settings.scaled(17), weight: .medium))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(isSelected ? settings.adaptiveColor(normal: chipGreen, highContrast: settings.selectedFillColor) : settings.cardFillColor)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(isSelected ? settings.selectedBorderColor : settings.adaptiveColor(normal: tanBorder, highContrast: .black), lineWidth: settings.borderLineWidth)
                )
                .shadow(color: .black.opacity(isSelected ? 0.2 : 0), radius: 4, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(interest)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(isSelected ? "Deselect \(interest)" : "Select \(interest)")
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }

    private var addMemberField: some View {
        HStack(spacing: 10) {
            TextField("Enter name or email", text: $newMemberName)
                .font(.system(size: settings.scaled(16)))
                .submitLabel(.done)
                .onSubmit { addMember() }

            Button { addMember() } label: {
                Image(systemName: "plus")
                    .font(.system(size: settings.scaled(16), weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(settings.adaptiveColor(normal: stepperGreen, highContrast: .black))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add member")
            .disabled(newMemberName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(settings.cardFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(settings.extraContrast ? .black : tanBorder, lineWidth: settings.borderLineWidth)
        )
    }

    private var membersList: some View {
        VStack(spacing: 0) {
            ForEach(Array(members.enumerated()), id: \.offset) { index, member in
                HStack(spacing: 12) {
                    Circle()
                        .fill(memberColor(for: index))
                        .frame(width: 36, height: 36)
                        .overlay(
                            Text(String(member.prefix(1)).uppercased())
                                .font(.system(size: settings.scaled(15), weight: .semibold))
                                .foregroundStyle(.white)
                        )

                    Text(member)
                        .font(.system(size: settings.scaled(16)))
                        .foregroundStyle(.black)

                    Spacer()

                    Button {
                        let i = index
                        _ = withAnimation(.easeInOut(duration: 0.2)) {
                            members.remove(at: i)
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: settings.scaled(13), weight: .semibold))
                            .foregroundStyle(settings.secondaryTextColor)
                            .frame(width: 28, height: 28)
                            .background(settings.controlFillColor)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(member)")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                if index < members.count - 1 {
                    Divider()
                        .padding(.leading, 62)
                }
            }
        }
        .background(settings.cardFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(settings.extraContrast ? .black : tanBorder, lineWidth: settings.borderLineWidth)
        )
    }

    private func addMember() {
        let name = newMemberName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            members.append(name)
        }
        newMemberName = ""
    }

    private func memberColor(for index: Int) -> Color {
        let colors: [Color] = [
            Color(red: 0.45, green: 0.62, blue: 0.38),
            Color(red: 0.62, green: 0.45, blue: 0.55),
            Color(red: 0.88, green: 0.52, blue: 0.28),
            Color(red: 0.11, green: 0.29, blue: 0.19),
            Color(red: 0.55, green: 0.48, blue: 0.38),
            Color(red: 0.36, green: 0.55, blue: 0.66),
        ]
        return colors[index % colors.count]
    }

    private func createGroup() {
        let allSelected = interests.filter { selectedInterests.contains($0) }
        let category = allSelected.first ?? "General"
        let style = Self.categoryStyles[category] ?? ([Color(red: 0.55, green: 0.60, blue: 0.50), Color(red: 0.75, green: 0.80, blue: 0.70)], "person.3.fill")
        let group = GroupItem(
            name: groupName.trimmingCharacters(in: .whitespaces),
            category: category,
            lastActive: "Just now",
            memberCount: members.count + 1,
            points: max((members.count + 1) * 12, 24),
            isJoined: true,
            imageColors: style.0,
            imageIcon: style.1,
            customPhoto: groupPhoto,
            interests: allSelected
        )
        onCreate(group)
    }

    private static let categoryStyles: [String: ([Color], String)] = [
        "Cooking": ([Color(red: 0.85, green: 0.55, blue: 0.35), Color(red: 0.95, green: 0.78, blue: 0.55)], "fork.knife"),
        "Gardening": ([Color(red: 0.45, green: 0.62, blue: 0.38), Color(red: 0.68, green: 0.78, blue: 0.52)], "leaf.fill"),
        "Travel": ([Color(red: 0.35, green: 0.62, blue: 0.60), Color(red: 0.55, green: 0.68, blue: 0.50)], "mountain.2.fill"),
        "Wellness": ([Color(red: 0.62, green: 0.55, blue: 0.72), Color(red: 0.85, green: 0.78, blue: 0.88)], "camera.macro"),
        "Music": ([Color(red: 0.55, green: 0.40, blue: 0.30), Color(red: 0.82, green: 0.66, blue: 0.48)], "guitars"),
        "Faith & Community": ([Color(red: 0.72, green: 0.60, blue: 0.45), Color(red: 0.90, green: 0.80, blue: 0.65)], "hands.sparkles")
    ]
}

#Preview {
    CreateGroupView(onBack: {}, onCreate: { _ in })
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
        .environmentObject(TutorialManager())
}
