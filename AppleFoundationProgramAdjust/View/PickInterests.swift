//
//  PickInterests.swift
//  AppleFoundationProgramAdjust
//
//  The interests page: a searchable grid of ten hobby tiles where the
//  person picks between two and four interests, then taps Confirm. Used
//  in two places — during first-time setup ("Pick Your Interests", which
//  then opens the home page) and again from the profile page ("Change
//  your interests", which updates the suggested groups). Backing out
//  without confirming leaves everything unchanged.
//

import SwiftUI

struct PickInterests: View {
    let title: String
    let onConfirm: (([String]) -> Void)?
    let onBack: (() -> Void)?
    let onSignOut: (() -> Void)?

    @EnvironmentObject private var settings: AppSettings
    @State private var showContent = false
    @State private var searchText = ""
    @State private var selected: Set<String>

    init(
        title: String = "Pick Your Interests",
        initialSelection: [String] = [],
        onConfirm: (([String]) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onSignOut: (() -> Void)? = nil
    ) {
        self.title = title
        self.onConfirm = onConfirm
        self.onBack = onBack
        self.onSignOut = onSignOut
        _selected = State(initialValue: Set(initialSelection))
    }

    private let maxSelection = 4
    private let minSelection = 2

    private let interests = Interest.all

    private var selectedNames: [String] {
        interests.map(\.name).filter { selected.contains($0) }
    }

    private var filteredInterests: [Interest] {
        guard !searchText.isEmpty else { return interests }
        return interests.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        ZStack {
            if showContent {
                HomeView(selectedInterests: selectedNames, onSignOut: onSignOut)
                    .transition(.opacity)
            } else {
                interestsView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showContent)
    }

    private var interestsView: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 190, height: 190)
                .blur(radius: 10)
                .offset(x: 175, y: -400)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.85 : 0.65))
                .frame(width: 300, height: 300)
                .blur(radius: 12)
                .offset(x: -140, y: 330)
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                if let onBack {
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
                    .padding(.top, 8)
                }

                Text(title)
                    .font(.system(size: settings.scaled(34), weight: .semibold, design: .serif))
                    .foregroundStyle(settings.titleColor)
                    .padding(.top, onBack == nil ? 24 : 8)

                Text("Pick at least \(minSelection) to find your perfect groups.")
                    .font(.system(size: settings.scaled(16)))
                    .foregroundStyle(settings.primaryTextColor)
                    .padding(.top, 10)

                searchBar
                    .padding(.top, 22)
                    .padding(.horizontal, 24)

                Text("\(selected.count) of \(maxSelection) selected")
                    .font(.system(size: settings.scaled(16)))
                    .foregroundStyle(settings.secondaryTextColor)
                    .padding(.top, 16)

                ScrollView(showsIndicators: false) {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 26),
                            GridItem(.flexible(), spacing: 26)
                        ],
                        spacing: 26
                    ) {
                        ForEach(filteredInterests) { interest in
                            interestCard(interest)
                        }
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, 20)
                    .padding(.bottom, 120)
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .overlay(alignment: .bottom) {
            if selected.count >= minSelection {
                Button {
                    settings.savedInterests = selectedNames
                    if let onConfirm {
                        onConfirm(selectedNames)
                    } else {
                        showContent = true
                    }
                } label: {
                    Text("Confirm")
                        .font(.system(size: settings.scaled(18), weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(settings.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 34)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: selected.count >= minSelection)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.black.opacity(0.4))
            TextField("Search", text: $searchText)
                .font(.system(size: settings.scaled(17)))
            Image(systemName: "mic")
                .foregroundStyle(Color.black.opacity(0.5))
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background(settings.controlFillColor)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(settings.accentBorderColor, lineWidth: settings.borderLineWidth))
    }

    private func interestCard(_ interest: Interest) -> some View {
        let isSelected = selected.contains(interest.name)
        return Button {
            toggle(interest)
        } label: {
            VStack(spacing: 14) {
                Group {
                    if let assetName = interest.assetName {
                        Image(assetName)
                            .resizable()
                            .scaledToFit()
                    } else {
                        Image(systemName: interest.icon)
                            .font(.system(size: settings.scaled(52), weight: .regular))
                            .foregroundStyle(.black)
                    }
                }
                .frame(height: 64)
                Text(interest.name)
                    .font(.system(size: settings.scaled(17), weight: .semibold))
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 158)
            .background(isSelected ? settings.selectedFillColor : settings.controlFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? settings.selectedBorderColor : settings.accentBorderColor, lineWidth: settings.extraContrast ? 2.2 : 1.2)
            )
            .shadow(color: .black.opacity(0.15), radius: 5, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(interest.name)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(isSelected ? "Deselect \(interest.name)" : (selected.count < maxSelection ? "Select \(interest.name)" : "Maximum selections reached"))
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }

    private func toggle(_ interest: Interest) {
        if selected.contains(interest.name) {
            selected.remove(interest.name)
        } else if selected.count < maxSelection {
            selected.insert(interest.name)
        }
    }
}

#Preview {
    PickInterests()
        .environmentObject(AppSettings())
}
