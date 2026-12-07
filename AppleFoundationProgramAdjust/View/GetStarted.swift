//
//  GetStarted.swift
//  AppleFoundationProgramAdjust
//
//  Created by Duy Anh Nguyen on 17/7/2026.
//
//  The welcome screen shown after the splash. It introduces the app with
//  its logo and tagline ("find what connects you") and has one
//  orange "Get Started" button that takes the person to the log in /
//  sign up screen.
//

import SwiftUI

struct GetStarted: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var showContent = false

    var body: some View {
        ZStack {
            if showContent {
                AuthView(onBack: { showContent = false })
                    .transition(.opacity)
            } else {
                getStartedView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showContent)
    }

    private var getStartedView: some View {
        ZStack {
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 210, height: 210)
                .blur(radius: 10)
                .offset(x: 115, y: -280)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.9 : 0.7))
                .frame(width: 95, height: 95)
                .blur(radius: 8)
                .offset(x: -175, y: -195)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativePeach.opacity(settings.extraContrast ? 0.95 : 0.75))
                .frame(width: 150, height: 150)
                .blur(radius: 10)
                .offset(x: 55, y: 120)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.85 : 0.65))
                .frame(width: 235, height: 235)
                .blur(radius: 10)
                .offset(x: -135, y: 330)
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                Spacer()

                Image("Connect")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 140, height: 140)

                Text("WeConnect")
                    .font(.custom("Basic-Regular", size: settings.scaled(38)))
                    .foregroundStyle(settings.wordmarkGradient)
                    .padding(.top, 22)

                Text("find what connects you")
                    .font(.system(size: 16, weight: .semibold))
                    .italic()
                    .foregroundStyle(settings.secondaryTextColor)
                    .padding(.top, 10)

                Spacer()

                Button {
                    showContent = true
                } label: {
                    Text("Get Started")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(settings.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 4)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 92)
            }
        }
        .ignoresSafeArea()
    }
}

#Preview {
    GetStarted()
        .environmentObject(AppSettings())
}
