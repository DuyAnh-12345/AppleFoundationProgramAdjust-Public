//
//  OnboardingView.swift
//  AppleFoundationProgramAdjust
//
//  Three swipeable onboarding pages shown after login / sign up and
//  before Pick Your Interests. Each page highlights a core feature:
//  joining groups, completing tasks, and chatting with your team.
//  Skip jumps straight ahead; Get Started on the last page continues.
//

import SwiftUI

struct OnboardingView: View {
    var onContinue: () -> Void

    @EnvironmentObject private var settings: AppSettings
    @State private var currentPage = 0

    private let pages: [(icon: String, iconBG: Color, accentIcons: [(String, Color, CGFloat, CGFloat)], title: String, highlight: String, highlightColor: Color, subtitle: String)] = [
        (
            icon: "person.3.fill",
            iconBG: Color(red: 0.11, green: 0.29, blue: 0.19),
            accentIcons: [
                ("face.smiling.inverse", Color(red: 0.88, green: 0.52, blue: 0.28), -20, -8),
                ("face.smiling.inverse", Color(red: 0.45, green: 0.62, blue: 0.38), 16, 18),
                ("plus.circle.fill", Color(red: 0.11, green: 0.29, blue: 0.19), 32, -18),
            ],
            title: "Join a ",
            highlight: "group",
            highlightColor: Color(red: 0.11, green: 0.29, blue: 0.19),
            subtitle: "find your people"
        ),
        (
            icon: "camera.fill",
            iconBG: Color(red: 0.82, green: 0.35, blue: 0.22),
            accentIcons: [
                ("star.fill", Color(red: 0.88, green: 0.68, blue: 0.38), -28, -22),
                ("star.fill", Color(red: 0.75, green: 0.58, blue: 0.32), 30, 20),
            ],
            title: "Do fun ",
            highlight: "tasks",
            highlightColor: Color(red: 0.82, green: 0.35, blue: 0.22),
            subtitle: "one small challenge, every week"
        ),
        (
            icon: "bubble.left.and.bubble.right.fill",
            iconBG: Color(red: 0.82, green: 0.35, blue: 0.22),
            accentIcons: [
                ("ellipsis", Color(red: 0.45, green: 0.62, blue: 0.38), -22, 10),
                ("ellipsis", Color(red: 0.45, green: 0.62, blue: 0.38), 24, -14),
            ],
            title: "Chat with your\n",
            highlight: "team",
            highlightColor: Color(red: 0.82, green: 0.35, blue: 0.22),
            subtitle: "cheer each other on, every step"
        ),
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 240, height: 240)
                .blur(radius: 12)
                .offset(x: -80, y: 60)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.85 : 0.65))
                .frame(width: 200, height: 200)
                .blur(radius: 12)
                .offset(x: 120, y: -200)
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                HStack {
                    if currentPage > 0 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                currentPage -= 1
                            }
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
                    }

                    Spacer()

                    if currentPage < pages.count - 1 {
                        Button {
                            onContinue()
                        } label: {
                            Text("Skip")
                                .font(.system(size: settings.scaled(17), weight: .semibold))
                                .foregroundStyle(.black)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .frame(minHeight: 36)

                Spacer()

                TabView(selection: $currentPage) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        pageContent(page)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                pageIndicator
                    .padding(.top, 20)

                Spacer()

                Button {
                    if currentPage < pages.count - 1 {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            currentPage += 1
                        }
                    } else {
                        onContinue()
                    }
                } label: {
                    Text(currentPage < pages.count - 1 ? "Continue" : "Get Started")
                        .font(.system(size: settings.scaled(18), weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(settings.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 40)

                Spacer().frame(height: 40)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: currentPage)
    }

    // MARK: - Page content

    private func pageContent(_ page: (icon: String, iconBG: Color, accentIcons: [(String, Color, CGFloat, CGFloat)], title: String, highlight: String, highlightColor: Color, subtitle: String)) -> some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.7))
                    .frame(width: 120, height: 120)
                    .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)

                Image(systemName: page.icon)
                    .font(.system(size: settings.scaled(40)))
                    .foregroundStyle(page.iconBG)

                ForEach(Array(page.accentIcons.enumerated()), id: \.offset) { _, accent in
                    Image(systemName: accent.0)
                        .font(.system(size: settings.scaled(16)))
                        .foregroundStyle(accent.1)
                        .offset(x: accent.2, y: accent.3)
                        .offset(x: accent.2 > 0 ? 40 : -40, y: accent.3 > 0 ? 40 : -40)
                }
            }
            .frame(height: 160)

            Text("\(Text(page.title).foregroundStyle(settings.titleColor))\(Text(page.highlight).foregroundStyle(page.highlightColor))")
                .font(.system(size: settings.scaled(32), weight: .bold, design: .serif))
                .multilineTextAlignment(.center)
                .padding(.top, 24)

            Text(page.subtitle)
                .font(.system(size: settings.scaled(17)))
                .foregroundStyle(settings.secondaryTextColor)
                .italic()
                .padding(.top, 10)
        }
    }

    // MARK: - Page indicator

    private var pageIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<pages.count, id: \.self) { index in
                Capsule()
                    .fill(index == currentPage ? settings.accentColor : settings.secondaryTextColor.opacity(0.35))
                    .frame(width: index == currentPage ? 22 : 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(currentPage + 1) of \(pages.count)")
    }
}

#Preview {
    OnboardingView(onContinue: {})
        .environmentObject(AppSettings())
}
