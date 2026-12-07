//
//  TutorialOverlay.swift
//  AppleFoundationProgramAdjust
//

import SwiftUI

// MARK: - Frame capture helper

extension View {
    func captureFrame(to binding: Binding<CGRect>) -> some View {
        self.background(
            GeometryReader { geo in
                // Track the full frame, not just size, so the captured rect stays
                // accurate when the view moves within a scroll container (e.g. a
                // tour step that scrolls a lower section into view).
                Color.clear
                    .onAppear { binding.wrappedValue = geo.frame(in: .global) }
                    .onChange(of: geo.frame(in: .global)) { _, newFrame in
                        binding.wrappedValue = newFrame
                    }
            }
        )
    }

    @ViewBuilder
    func captureFrameIf(_ condition: Bool, to binding: Binding<CGRect>) -> some View {
        if condition {
            self.captureFrame(to: binding)
        } else {
            self
        }
    }
}

// MARK: - Welcome popup

struct WelcomePopup: View {
    let userName: String
    var onSkip: () -> Void
    var onStart: () -> Void

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Text("Hello \(userName)!")
                    .font(.system(size: settings.scaled(24), weight: .bold, design: .serif))
                    .foregroundStyle(settings.titleColor)
                    .multilineTextAlignment(.center)

                Text("Congratulations on creating your Connect account. Would you like a quick tour to help you find your first group?")
                    .font(.system(size: settings.scaled(15)))
                    .foregroundStyle(.black.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 16) {
                    Button { onSkip() } label: {
                        Text("Skip")
                            .font(.system(size: settings.scaled(16), weight: .semibold))
                            .foregroundStyle(settings.accentColor)
                    }
                    .buttonStyle(.plain)

                    Button { onStart() } label: {
                        Text("Yes, show me")
                            .font(.system(size: settings.scaled(16), weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(settings.darkGreenColor)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(28)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(red: 0.98, green: 0.96, blue: 0.91))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.black.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 8)
            .padding(.horizontal, 32)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .transition(.opacity)
    }
}

// MARK: - Spotlight tutorial overlay

struct SpotlightOverlay: View {
    let spotlightFrame: CGRect
    let step: Int
    let totalSteps: Int
    let title: String
    let bodyText: String
    let tooltipBelow: Bool
    var onNext: () -> Void
    /// Lets the user revisit the previous tooltip. Omitted (nil) or on the
    /// first step of a tour, no Back control is shown.
    var onBack: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings

    private let glowColor = Color(red: 0.40, green: 0.58, blue: 0.32)
    private let cardBackground = Color(red: 0.98, green: 0.96, blue: 0.91)
    private let spotPadding: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            let fullRect = CGRect(origin: .zero, size: geo.size)
            let expandedSpotlight = spotlightFrame.insetBy(dx: -spotPadding, dy: -spotPadding)
            let spaceBelow = geo.size.height - expandedSpotlight.maxY
            let showBelow = tooltipBelow && spaceBelow > 280

            ZStack {
                dimmedOverlay(fullSize: fullRect.size, hole: expandedSpotlight)

                if spotlightFrame != .zero {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(glowColor, lineWidth: 3)
                        .frame(width: expandedSpotlight.width, height: expandedSpotlight.height)
                        .position(x: expandedSpotlight.midX, y: expandedSpotlight.midY)
                        .shadow(color: glowColor.opacity(0.6), radius: 12)
                        .shadow(color: glowColor.opacity(0.3), radius: 24)
                }

                VStack(spacing: 0) {
                    if showBelow {
                        Spacer().frame(height: max(expandedSpotlight.maxY + 16, 80))
                    } else {
                        Spacer(minLength: 20)
                    }

                    tooltipCard
                        .padding(.horizontal, 28)

                    if !showBelow {
                        Spacer().frame(height: max(geo.size.height - expandedSpotlight.minY + 16, 80))
                    } else {
                        Spacer(minLength: 20)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
    }

    private func dimmedOverlay(fullSize: CGSize, hole: CGRect) -> some View {
        Rectangle()
            .fill(Color.black.opacity(0.5))
            .frame(width: fullSize.width, height: fullSize.height)
            .mask(
                ZStack {
                    Rectangle()
                    if spotlightFrame != .zero {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .frame(width: hole.width, height: hole.height)
                            .position(x: hole.midX, y: hole.midY)
                            .blendMode(.destinationOut)
                    }
                }
                .compositingGroup()
            )
    }

    private var tooltipCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if step > 0, let onBack {
                Button { onBack() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: settings.scaled(15), weight: .semibold))
                        Text("Back")
                            .font(.system(size: settings.scaled(15), weight: .semibold))
                    }
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
            }

            Text(title)
                .font(.system(size: settings.scaled(22), weight: .bold, design: .serif))
                .foregroundStyle(settings.titleColor)

            Text(bodyText)
                .font(.system(size: settings.scaled(15)))
                .foregroundStyle(.black.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("\(step + 1) of \(totalSteps)")
                    .font(.system(size: settings.scaled(14), weight: .medium))
                    .foregroundStyle(settings.accentColor)

                Spacer()

                Button { onNext() } label: {
                    Text("Okay")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(settings.darkGreenColor)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 16, x: 0, y: 6)
    }
}

// MARK: - Simple tooltip (no spotlight, for centered overlays)

struct TutorialTooltip: View {
    let step: Int
    let totalSteps: Int
    let title: String
    let bodyText: String
    let position: TutorialPosition
    var onNext: () -> Void

    @EnvironmentObject private var settings: AppSettings

    private let cardBackground = Color(red: 0.98, green: 0.96, blue: 0.91)

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()

            VStack {
                if position == .bottom || position == .center {
                    Spacer()
                }

                tooltipCard
                    .padding(.horizontal, 28)

                if position == .top || position == .center {
                    Spacer()
                }
            }
            .padding(.vertical, position == .center ? 0 : 60)
        }
        .transition(.opacity)
    }

    private var tooltipCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: settings.scaled(22), weight: .bold, design: .serif))
                .foregroundStyle(settings.titleColor)

            Text(bodyText)
                .font(.system(size: settings.scaled(15)))
                .foregroundStyle(.black.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("\(step + 1) of \(totalSteps)")
                    .font(.system(size: settings.scaled(14), weight: .medium))
                    .foregroundStyle(settings.accentColor)

                Spacer()

                Button { onNext() } label: {
                    Text("Okay")
                        .font(.system(size: settings.scaled(16), weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(settings.darkGreenColor)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 16, x: 0, y: 6)
    }
}
