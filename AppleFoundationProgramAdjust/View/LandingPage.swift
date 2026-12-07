//
//  LandingPage.swift
//  AppleFoundationProgramAdjust
//
//  Created by Duy Anh Nguyen on 17/7/2026.
//
//  The splash screen — the first thing a person sees when the app opens.
//  It shows the logo and the app name "Connect" on the pastel background,
//  then automatically moves on to the Get Started screen after three
//  seconds.
//

import SwiftUI

struct LandingPage: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var showGetStarted = false

    var body: some View {
        ZStack {
            if showGetStarted {
                GetStarted()
                    .transition(.opacity)
            } else {
                splashView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: showGetStarted)
        .task {
            try? await Task.sleep(for: .seconds(3))
            showGetStarted = true
        }
    }

    private var splashView: some View {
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
                .offset(x: 95, y: 25)
                .accessibilityHidden(true)

            Circle()
                .fill(settings.decorativeGreen.opacity(settings.extraContrast ? 0.85 : 0.65))
                .frame(width: 235, height: 235)
                .blur(radius: 10)
                .offset(x: -135, y: 330)
                .accessibilityHidden(true)

            VStack(spacing: 28) {
                Image("Connect")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 140, height: 140)

                Text("WeConnect")
                    .font(.custom("Basic-Regular", size: settings.scaled(38)))
                    .fontWeight(.bold)
                    .foregroundStyle(settings.wordmarkGradient)
            }
        }
        .ignoresSafeArea()
    }
}

#Preview {
    LandingPage()
        .environmentObject(AppSettings())
}
