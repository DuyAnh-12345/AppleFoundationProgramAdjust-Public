//
//  TasksListView.swift
//  AppleFoundationProgramAdjust
//
//  Lists the week's tasks for a group with a progress bar and
//  Shared / Your Tasks toggle. Each person gets 3 individual tasks
//  and the group shares 3 tasks. Tapping "View" on a card opens
//  the individual task detail (WeeklyTaskView).
//

import SwiftUI

struct TaskItem: Identifiable {
    let id = UUID()
    let task: WeeklyTask
    var isCompleted: Bool
}

struct TasksListView: View {
    let group: GroupItem
    let taskImagePosts: [TaskImagePost]
    var onBack: () -> Void
    var onShare: (UIImage, String, String) -> Void

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @State private var selectedTab = 1
    @State private var selectedTask: WeeklyTask?
    @State private var showTaskDetail = false
    @State private var tabToggleFrame: CGRect = .zero

    private var currentWeekPosts: [TaskImagePost] {
        guard let week = Calendar.autoupdatingCurrent.dateInterval(of: .weekOfYear, for: Date()) else { return [] }
        return taskImagePosts.filter { week.contains(Date(timeIntervalSince1970: $0.timestamp)) }
    }

    private var currentUID: String? {
        accountStore.currentAccount.firebaseUID ?? FirebaseService.shared.currentUID
    }

    private var yourCompletedPrompts: Set<String> {
        Set(currentWeekPosts.filter { $0.senderUID == currentUID }.map(\.taskPrompt))
    }

    private var sharedCompletedPrompts: Set<String> {
        Set(currentWeekPosts.map(\.taskPrompt))
    }

    private var yourTasks: [TaskItem] {
        let completed = yourCompletedPrompts
        let categoryTask = tasksByCategory[group.category] ?? defaultTask
        return [
            TaskItem(task: categoryTask, isCompleted: completed.contains(categoryTask.prompt)),
            TaskItem(task: WeeklyTask(prompt: "Share a photo that made you smile today", imageIcon: "face.smiling", imageColors: [Color(red: 0.55, green: 0.60, blue: 0.50), Color(red: 0.75, green: 0.80, blue: 0.70)]), isCompleted: completed.contains("Share a photo that made you smile today")),
            TaskItem(task: WeeklyTask(prompt: "Capture your morning view today", imageIcon: "sun.horizon", imageColors: [Color(red: 0.62, green: 0.55, blue: 0.72), Color(red: 0.85, green: 0.78, blue: 0.88)]), isCompleted: completed.contains("Capture your morning view today")),
        ]
    }

    private var sharedTasks: [TaskItem] {
        let completed = sharedCompletedPrompts
        return [
            TaskItem(task: WeeklyTask(prompt: "Show us something your group is grateful for", imageIcon: "heart.fill", imageColors: [Color(red: 0.78, green: 0.52, blue: 0.48), Color(red: 0.92, green: 0.72, blue: 0.68)]), isCompleted: completed.contains("Show us something your group is grateful for")),
            TaskItem(task: WeeklyTask(prompt: "Share something that inspires your group", imageIcon: "sparkles", imageColors: [Color(red: 0.72, green: 0.60, blue: 0.45), Color(red: 0.90, green: 0.80, blue: 0.65)]), isCompleted: completed.contains("Share something that inspires your group")),
            TaskItem(task: WeeklyTask(prompt: "Post a group photo or memory together", imageIcon: "person.3.fill", imageColors: [Color(red: 0.36, green: 0.55, blue: 0.66), Color(red: 0.66, green: 0.80, blue: 0.85)]), isCompleted: completed.contains("Post a group photo or memory together")),
        ]
    }

    private var allTasks: [TaskItem] { yourTasks + sharedTasks }
    private var completedCount: Int { allTasks.filter(\.isCompleted).count }
    private var totalCount: Int { allTasks.count }

    var body: some View {
        ZStack {
            if showTaskDetail, let task = selectedTask {
                WeeklyTaskView(
                    task: task,
                    group: group,
                    taskImagePosts: taskImagePosts,
                    onBack: { showTaskDetail = false },
                    onShare: { photo, description in
                        showTaskDetail = false
                        onShare(photo, description, task.prompt)
                    }
                )
                .transition(.opacity)
            } else {
                listContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showTaskDetail)
    }

    // MARK: - List content

    private var listContent: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        progressSection
                            .padding(.top, 20)

                        tabToggle
                            .padding(.top, 18)

                        if selectedTab == 0 {
                            taskCardsContent(sharedTasks)
                                .padding(.top, 20)
                        } else {
                            taskCardsContent(yourTasks)
                                .padding(.top, 20)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
            }

            if tutorial.chatTourStep == 2 {
                SpotlightOverlay(
                    spotlightFrame: tabToggleFrame,
                    step: 2,
                    totalSteps: 4,
                    title: "Shared tasks",
                    bodyText: "Shared tasks are completed together. Every member can contribute, and each contribution helps your group reach the same goal.",
                    tooltipBelow: true,
                    onNext: {
                        selectedTab = 1
                        tutorial.advanceChatTour(totalSteps: 4, accountStore: accountStore)
                    },
                    onBack: {
                        // Step 1 lives back in the chat thread, so close this
                        // screen the same way the normal Back button does.
                        tutorial.retreatChatTour()
                        onBack()
                    }
                )
            }

            if tutorial.chatTourStep == 3 {
                SpotlightOverlay(
                    spotlightFrame: tabToggleFrame,
                    step: 3,
                    totalSteps: 4,
                    title: "Your tasks",
                    bodyText: "Your tasks are completed individually by you. Finish a task, take a photo of what you did, and share it with your group.",
                    tooltipBelow: true,
                    onNext: { tutorial.advanceChatTour(totalSteps: 4, accountStore: accountStore) },
                    onBack: {
                        selectedTab = 0
                        tutorial.retreatChatTour()
                    }
                )
            }
        }
        .onAppear {
            if tutorial.chatTourStep == 2 { selectedTab = 0 }
        }
        .animation(.easeInOut(duration: 0.3), value: tutorial.chatTourStep)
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
        ZStack {
            Text("Tasks")
                .font(.system(size: settings.scaled(22), weight: .bold))
                .foregroundStyle(.black)

            HStack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: settings.scaled(19), weight: .semibold))
                        Text("Back")
                            .font(.system(size: settings.scaled(19), weight: .medium))
                    }
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)

                Spacer()

                Menu {
                    Button {} label: {
                        Label("Mark all done", systemImage: "checkmark.circle")
                    }
                    Button {} label: {
                        Label("Reset progress", systemImage: "arrow.counterclockwise")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: settings.scaled(22), weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 36, height: 36)
                        .rotationEffect(.degrees(90))
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 52)
        .background(settings.controlFillColor)
    }

    // MARK: - Progress

    private var progressSection: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(settings.darkGreenColor.opacity(0.2))
                        .frame(height: 10)

                    Capsule()
                        .fill(settings.darkGreenColor)
                        .frame(width: geo.size.width * CGFloat(completedCount) / CGFloat(totalCount), height: 10)
                }
            }
            .frame(height: 10)

            Text("\(completedCount) of \(totalCount) tasks done \u{2013} well on your way!")
                .font(.system(size: settings.scaled(15)))
                .foregroundStyle(settings.secondaryTextColor)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Tab toggle

    private var tabToggle: some View {
        HStack(spacing: 0) {
            tabButton("Shared Tasks", index: 0)
            tabButton("Your Tasks", index: 1)
        }
        .background(settings.cardFillColor)
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(settings.extraContrast ? .black : settings.darkGreenColor.opacity(0.4), lineWidth: settings.borderLineWidth)
        )
        .captureFrame(to: $tabToggleFrame)
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        Button {
            selectedTab = index
        } label: {
            Text(title)
                .font(.system(size: settings.scaled(16), weight: .semibold))
                .foregroundStyle(selectedTab == index ? .white : settings.darkGreenColor)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(selectedTab == index ? settings.darkGreenColor : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selectedTab == index ? [.isSelected] : [])
    }

    // MARK: - Task cards

    private func taskCardsContent(_ items: [TaskItem]) -> some View {
        VStack(spacing: 18) {
            ForEach(items) { item in
                taskCard(item)
            }
        }
    }

    private func taskCard(_ item: TaskItem) -> some View {
        Button {
            selectedTask = item.task
            showTaskDetail = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                LinearGradient(colors: item.task.imageColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(height: 180)
                    .overlay(
                        Image(systemName: item.task.imageIcon)
                            .font(.system(size: settings.scaled(48)))
                            .foregroundStyle(.white.opacity(0.45))
                    )
                    .overlay(alignment: .topTrailing) {
                        if item.isCompleted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: settings.scaled(26)))
                                .foregroundStyle(.white)
                                .padding(12)
                        }
                    }
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 14,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 14
                        )
                    )

                VStack(alignment: .leading, spacing: 8) {
                    Text(item.task.prompt)
                        .font(.system(size: settings.scaled(17), weight: .medium))
                        .foregroundStyle(.black)
                        .lineLimit(2)

                    HStack {
                        Spacer()
                        HStack(spacing: 4) {
                            Text("View")
                                .font(.system(size: settings.scaled(15), weight: .semibold))
                            Image(systemName: "arrow.right")
                                .font(.system(size: settings.scaled(15), weight: .semibold))
                        }
                        .foregroundStyle(settings.terracottaColor)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .background(settings.cardFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(settings.extraContrast ? .black : Color.black.opacity(0.1), lineWidth: settings.borderLineWidth)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.task.prompt). \(item.isCompleted ? "Completed" : "Not completed")")
        .accessibilityHint("Open this task")
    }
}

#Preview {
    TasksListView(group: GroupItem.sampleGroups[0], taskImagePosts: [], onBack: {}, onShare: { _, _, _ in })
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
        .environmentObject(TutorialManager())
}
