//
//  ChatThreadView.swift
//  AppleFoundationProgramAdjust
//
//  The inside of a group chat. Shows a "This Week's Tasks" banner that
//  opens the weekly challenge (take a photo, share it with the team).
//  A three-dot menu offers Group Settings, Leave, Block and Report —
//  each with a confirmation dialog. The input bar has emoji and mic
//  buttons. All actions are visual only; nothing talks to a server.
//

import PhotosUI
import SwiftUI

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let sender: String
    var text: String
    let isMe: Bool
    let time: String
    var isEdited: Bool = false
    var sentAt: Date = Date()
    var firebaseKey: String?

    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        lhs.id == rhs.id
    }
}

private enum ChatTimelineItem: Identifiable {
    case message(ChatMessage)
    case taskPost(TaskImagePost)

    var id: String {
        switch self {
        case .message(let message): return "message-\(message.firebaseKey ?? message.id.uuidString)"
        case .taskPost(let post): return "task-post-\(post.id)"
        }
    }

    var date: Date {
        switch self {
        case .message(let message): return message.sentAt
        case .taskPost(let post): return Date(timeIntervalSince1970: post.timestamp)
        }
    }
}

// MARK: - Sample task data

struct WeeklyTask {
    let prompt: String
    let imageIcon: String
    let imageColors: [Color]
}

struct CollageItem: Identifiable {
    let id: String
    let title: String
    let imageURL: URL?
    let localPhoto: UIImage?
    let height: CGFloat
}

let tasksByCategory: [String: WeeklyTask] = [
    "Travel": WeeklyTask(prompt: "Share a photo of your favourite place to walk", imageIcon: "figure.walk", imageColors: [Color(red: 0.35, green: 0.62, blue: 0.60), Color(red: 0.55, green: 0.68, blue: 0.50)]),
    "Cooking": WeeklyTask(prompt: "Find something in your kitchen older than 20 years", imageIcon: "fork.knife", imageColors: [Color(red: 0.85, green: 0.55, blue: 0.35), Color(red: 0.95, green: 0.78, blue: 0.55)]),
    "Gardening": WeeklyTask(prompt: "Show us what\u{2019}s blooming in your garden today", imageIcon: "leaf.fill", imageColors: [Color(red: 0.45, green: 0.62, blue: 0.38), Color(red: 0.68, green: 0.78, blue: 0.52)]),
    "Wellness": WeeklyTask(prompt: "Share your morning routine in one photo", imageIcon: "sun.horizon", imageColors: [Color(red: 0.62, green: 0.55, blue: 0.72), Color(red: 0.85, green: 0.78, blue: 0.88)]),
    "Music": WeeklyTask(prompt: "Show us the instrument or playlist that starts your day", imageIcon: "guitars", imageColors: [Color(red: 0.55, green: 0.40, blue: 0.30), Color(red: 0.82, green: 0.66, blue: 0.48)]),
    "Sports": WeeklyTask(prompt: "Capture your workout spot this week", imageIcon: "figure.run", imageColors: [Color(red: 0.36, green: 0.55, blue: 0.66), Color(red: 0.66, green: 0.80, blue: 0.85)]),
    "Reading": WeeklyTask(prompt: "Show us the book you\u{2019}re reading right now", imageIcon: "books.vertical", imageColors: [Color(red: 0.50, green: 0.42, blue: 0.55), Color(red: 0.78, green: 0.70, blue: 0.80)]),
    "Photography": WeeklyTask(prompt: "Take a photo of something beautiful near your home", imageIcon: "camera", imageColors: [Color(red: 0.35, green: 0.38, blue: 0.42), Color(red: 0.68, green: 0.72, blue: 0.76)]),
    "Art": WeeklyTask(prompt: "Share something you\u{2019}ve created this week", imageIcon: "paintpalette", imageColors: [Color(red: 0.60, green: 0.45, blue: 0.55), Color(red: 0.85, green: 0.72, blue: 0.78)]),
    "Faith & Community": WeeklyTask(prompt: "Share a place that brings you peace", imageIcon: "hands.sparkles", imageColors: [Color(red: 0.72, green: 0.60, blue: 0.45), Color(red: 0.90, green: 0.80, blue: 0.65)]),
]

let defaultTask = WeeklyTask(prompt: "Share a photo that made you smile today", imageIcon: "face.smiling", imageColors: [Color(red: 0.55, green: 0.60, blue: 0.50), Color(red: 0.75, green: 0.80, blue: 0.70)])

let sharedTaskPrompts: Set<String> = [
    "Show us something your group is grateful for",
    "Share something that inspires your group",
    "Post a group photo or memory together"
]

// MARK: - Team member avatars

let teamMembers: [(initial: String, color: Color)] = [
    ("O", Color(red: 0.11, green: 0.29, blue: 0.19)),
    ("K", Color(red: 0.45, green: 0.62, blue: 0.38)),
    ("M", Color(red: 0.62, green: 0.45, blue: 0.55)),
    ("J", Color(red: 0.88, green: 0.52, blue: 0.28)),
    ("R", Color(red: 0.55, green: 0.48, blue: 0.38)),
]

// MARK: - Chat thread

struct ChatThreadView: View {
    let group: GroupItem
    @Binding var messages: [ChatMessage]
    var onBack: () -> Void
    var onLeaveGroup: (() -> Void)? = nil

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var accountStore: TestAccountStore
    @EnvironmentObject private var tutorial: TutorialManager
    @StateObject private var recorder = AudioRecorder()
    @State private var messageText = ""
    @State private var isVoiceTypingEnabled = false
    @State private var showSettings = false
    @State private var showTask = false
    @State private var showCollage = false
    @State private var showLeaveAlert = false
    @State private var showBlockAlert = false
    @State private var showReportAlert = false
    @State private var taskImagePosts: [TaskImagePost] = []
    @State private var isUploadingTaskImage = false
    @State private var taskImageError: String?
    @State private var editingMessageID: UUID?
    @State private var messageToDelete: ChatMessage?
    @State private var showDeleteAlert = false
    @FocusState private var isComposerFocused: Bool
    @State private var showEmojiPicker = false
    @State private var taskBannerFrame: CGRect = .zero
    @State private var firebaseObserverHandle: UInt?
    @State private var firebaseChangeHandle: UInt?
    @State private var firebaseRemoveHandle: UInt?
    @State private var taskPostsObserverHandle: UInt?

    private let firebase = FirebaseService.shared
    private let bottomAnchorID = "chatBottomAnchor"

    private let quickEmojis: [String] = [
        "😀", "😂", "🥰", "😍", "😊", "😉", "😎", "🤔",
        "😢", "😭", "😡", "🥳", "👍", "👎", "👏", "🙏",
        "💪", "🙌", "❤️", "🔥", "🎉", "✨", "👀", "🤗",
        "😴", "🤩", "😇", "🤝", "🙋", "🌟", "🌈", "☕️",
        "🍕", "🎂", "⚽️", "🎵", "📸", "✅", "💯", "😅"
    ]

    private var task: WeeklyTask {
        tasksByCategory[group.category] ?? defaultTask
    }

    // Text and image posts share one oldest-to-newest timeline.
    private var chatTimeline: [ChatTimelineItem] {
        let textItems = messages.map(ChatTimelineItem.message)
        let photoItems = taskImagePosts.map(ChatTimelineItem.taskPost)
        return (textItems + photoItems).sorted {
            if $0.date == $1.date { return $0.id < $1.id }
            return $0.date < $1.date
        }
    }

    private var collageItems: [CollageItem] {
        taskImagePosts.sorted { $0.timestamp > $1.timestamp }.map { post in
            CollageItem(
                id: post.id,
                title: post.description.isEmpty ? post.taskPrompt : post.description,
                imageURL: URL(string: post.imageURL),
                localPhoto: nil,
                height: 250
            )
        }
    }

    var body: some View {
        ZStack {
            if showSettings {
                GroupSettingsView(
                    group: group,
                    onBack: { showSettings = false },
                    onLeaveGroup: {
                        showSettings = false
                        onLeaveGroup?()
                    }
                )
                .transition(.opacity)
            } else if showCollage {
                AccessCollageView(
                    items: collageItems,
                    onBack: { showCollage = false }
                )
                .environmentObject(settings)
                .transition(.opacity)
            } else if showTask {
                TasksListView(
                    group: group,
                    taskImagePosts: taskImagePosts,
                    onBack: { showTask = false },
                    onShare: { photo, description, taskPrompt in
                        showTask = false
                        uploadTaskImage(photo, description: description, taskPrompt: taskPrompt)
                    }
                )
                .transition(.opacity)
            } else {
                threadContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showSettings)
        .animation(.easeInOut(duration: 0.25), value: showCollage)
        .animation(.easeInOut(duration: 0.25), value: showTask)
        .onAppear {
            if tutorial.chatTourStep == 0 { tutorial.chatTourStep = 1 }
            startFirebaseObserver()
        }
        .onDisappear {
            stopFirebaseObserver()
        }
    }

    private var threadContent: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar

                taskBanner
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            if messages.isEmpty && taskImagePosts.isEmpty && !isUploadingTaskImage {
                                emptyChatState
                            } else {
                                ForEach(Array(chatTimeline.enumerated()), id: \.element.id) { index, item in
                                    if index == 0 || !Calendar.autoupdatingCurrent.isDate(
                                        item.date,
                                        inSameDayAs: chatTimeline[index - 1].date
                                    ) {
                                        daySeparator(for: item.date)
                                    }
                                    timelineRow(item)
                                }

                                if isUploadingTaskImage {
                                    uploadingTaskPhotoBubble
                                }
                            }

                            Color.clear
                                .frame(height: 1)
                                .id(bottomAnchorID)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 20)
                    }
                    .onTapGesture {
                        isComposerFocused = false
                        showEmojiPicker = false
                    }
                    .onChange(of: messages.count) { _, _ in
                        withAnimation(.easeOut(duration: 0.25)) {
                            proxy.scrollTo(bottomAnchorID, anchor: .bottom)
                        }
                    }
                    .onChange(of: taskImagePosts.count) { _, _ in
                        withAnimation(.easeOut(duration: 0.25)) {
                            proxy.scrollTo(bottomAnchorID, anchor: .bottom)
                        }
                    }
                    .onAppear {
                        proxy.scrollTo(bottomAnchorID, anchor: .bottom)
                    }
                }

                composerArea
            }

            if tutorial.chatTourStep == 1 {
                SpotlightOverlay(
                    spotlightFrame: taskBannerFrame,
                    step: 1,
                    totalSteps: 4,
                    title: "This week's tasks",
                    bodyText: "This is your group's chat. You can share messages, photos, and encouragement here. Tap \"This Week's Tasks\" at the top to see the current challenges.",
                    tooltipBelow: true,
                    onNext: {
                        tutorial.advanceChatTour(totalSteps: 4, accountStore: accountStore)
                        showTask = true
                    },
                    onBack: {
                        // Step 0 lives back on the chat list, so close this
                        // thread the same way the normal Back button does.
                        tutorial.retreatChatTour()
                        onBack()
                    }
                )
            }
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
        .alert("Are you sure?", isPresented: $showLeaveAlert) {
            Button("Leave group", role: .destructive) { onLeaveGroup?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("If you leave the group all the chat history will be lost along with your photos.")
        }
        .alert("Are you sure?", isPresented: $showBlockAlert) {
            Button("Block group", role: .destructive) { onLeaveGroup?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("If you block the group, you won\u{2019}t receive any new messages.")
        }
        .alert("Are you sure?", isPresented: $showReportAlert) {
            Button("Report group", role: .destructive) {}
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your group will be reported and reviewed by our team")
        }
        .alert("Delete message?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) { deleteMessage() }
            Button("Cancel", role: .cancel) { messageToDelete = nil }
        } message: {
            Text("This message will be removed for everyone in the group.")
        }
        .alert("Couldn’t share photo", isPresented: Binding(
            get: { taskImageError != nil },
            set: { if !$0 { taskImageError = nil } }
        )) {
            Button("OK", role: .cancel) { taskImageError = nil }
        } message: {
            Text(taskImageError ?? "Please try again.")
        }
    }

    private var emptyChatState: some View {
        VStack(spacing: 14) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: settings.scaled(42)))
                .foregroundStyle(settings.secondaryTextColor)

            Text("No messages yet")
                .font(.system(size: settings.scaled(22), weight: .semibold))
                .foregroundStyle(settings.titleColor)

            Text("Start the conversation with your group here.")
                .font(.system(size: settings.scaled(15)))
                .foregroundStyle(settings.secondaryTextColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    // MARK: - Task banner

    private var taskBanner: some View {
        Button { showTask = true } label: {
            HStack {
                Text("This Week\u{2019}s Tasks")
                    .font(.system(size: settings.scaled(16), weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.system(size: settings.scaled(16), weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 20)
            .frame(height: 46)
            .background(settings.darkGreenColor)
            .clipShape(Capsule())
            .captureFrame(to: $taskBannerFrame)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("This Week's Tasks")
        .accessibilityHint("View weekly challenges for this group")
    }

    // MARK: - Top bar

    private var topBar: some View {
        ZStack {
            Text(group.name)
                .font(.system(size: settings.scaled(22), weight: .bold, design: .serif))
                .foregroundStyle(settings.titleColor)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 72)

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
                    Button {
                        showSettings = true
                    } label: {
                        Label("Group Settings", systemImage: "gearshape")
                    }
                    Button {
                        showLeaveAlert = true
                    } label: {
                        Label("Leave Group", systemImage: "person.badge.minus")
                    }
                    Button {
                        showBlockAlert = true
                    } label: {
                        Label("Block Group", systemImage: "person.badge.minus")
                    }
                    Button(role: .destructive) {
                        showReportAlert = true
                    } label: {
                        Label("Report Group", systemImage: "exclamationmark.triangle")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: settings.scaled(22), weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 36, height: 36)
                        .rotationEffect(.degrees(90))
                }
                .accessibilityLabel("More options")
            }
            .padding(.horizontal, 16)
        }
        .frame(minHeight: settings.scaled(52))
        .background(settings.controlFillColor)
    }

    // MARK: - Chat bubbles

    private func chatBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.isMe { Spacer(minLength: 60) }

            VStack(alignment: message.isMe ? .trailing : .leading, spacing: 4) {
                if !message.isMe {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(avatarColor(for: message.sender))
                            .frame(width: settings.scaled(28), height: settings.scaled(28))
                            .overlay(
                                Text(String(message.sender.prefix(1)))
                                    .font(.system(size: settings.scaled(13), weight: .semibold))
                                    .foregroundStyle(.white)
                            )
                        Text(message.sender)
                            .font(.system(size: settings.scaled(13), weight: .semibold))
                            .foregroundStyle(settings.accentColor)
                    }
                }

                messageTextBubble(message)

                Text(message.isEdited ? "\(message.time) · edited" : message.time)
                    .font(.system(size: settings.scaled(12)))
                    .foregroundStyle(settings.secondaryTextColor)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(message.isMe ? "You" : message.sender): \(message.text). \(message.time)\(message.isEdited ? ", edited" : "")")

            if !message.isMe { Spacer(minLength: 60) }
        }
    }

    @ViewBuilder
    private func timelineRow(_ item: ChatTimelineItem) -> some View {
        switch item {
        case .message(let message):
            chatBubble(message)
        case .taskPost(let post):
            taskPhotoBubble(post)
        }
    }

    private func daySeparator(for date: Date) -> some View {
        Text(dayLabel(for: date))
            .font(.system(size: settings.scaled(13), weight: .semibold))
            .foregroundStyle(settings.secondaryTextColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(settings.mutedFillColor)
            .clipShape(Capsule())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private func dayLabel(for date: Date) -> String {
        let calendar = Calendar.autoupdatingCurrent
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
    }

    @ViewBuilder
    private func messageTextBubble(_ message: ChatMessage) -> some View {
        let bubble = Text(message.text)
            .font(.system(size: settings.scaled(16)))
            .foregroundStyle(message.isMe ? .white : .black)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                (editingMessageID == message.id ? settings.darkGreenColor : (message.isMe ? settings.accentColor : settings.cardFillColor))
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .fixedSize(horizontal: false, vertical: true)

        // Only the sender can edit or delete their own message.
        if message.isMe {
            bubble.contextMenu {
                Button {
                    startEditing(message)
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    messageToDelete = message
                    showDeleteAlert = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        } else {
            bubble
        }
    }



    private func taskPhotoBubble(_ post: TaskImagePost) -> some View {
        HStack {
            if post.senderUID == (accountStore.currentAccount.firebaseUID ?? firebase.currentUID) {
                Spacer(minLength: 60)
            }
            VStack(alignment: post.senderUID == (accountStore.currentAccount.firebaseUID ?? firebase.currentUID) ? .trailing : .leading, spacing: 6) {
                if post.senderUID != (accountStore.currentAccount.firebaseUID ?? firebase.currentUID) {
                    Text(post.senderName)
                        .font(.system(size: settings.scaled(13), weight: .semibold))
                        .foregroundStyle(settings.accentColor)
                }
                VStack(spacing: 0) {
                    AsyncImage(url: URL(string: post.imageURL)) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else if phase.error != nil {
                            Image(systemName: "photo.badge.exclamationmark")
                                .font(.system(size: 34)).foregroundStyle(.white.opacity(0.8))
                        } else {
                            ProgressView().tint(.white)
                        }
                    }
                    .frame(width: 210, height: 158)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if !post.description.isEmpty {
                        Text(post.description)
                            .font(.system(size: settings.scaled(16)))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .frame(width: 210)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)
                    }
                }
                .padding(7)
                .background(settings.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Text(Date(timeIntervalSince1970: post.timestamp).formatted(date: .omitted, time: .shortened))
                    .font(.system(size: settings.scaled(12)))
                    .foregroundStyle(settings.secondaryTextColor)
            }
            if post.senderUID != (accountStore.currentAccount.firebaseUID ?? firebase.currentUID) {
                Spacer(minLength: 60)
            }
        }
    }

    private var uploadingTaskPhotoBubble: some View {
        HStack {
            Spacer(minLength: 60)
            HStack(spacing: 10) {
                ProgressView().tint(.white)
                Text("Sharing photo…")
                    .font(.system(size: settings.scaled(15), weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 18).frame(height: 48)
            .background(settings.accentColor)
            .clipShape(Capsule())
        }
    }

    private func avatarColor(for name: String) -> Color {
        switch name {
        case "Ken", "Harry": return Color(red: 0.45, green: 0.62, blue: 0.38)
        case "Margaret": return Color(red: 0.62, green: 0.45, blue: 0.55)
        default: return Color(red: 0.55, green: 0.48, blue: 0.72)
        }
    }

    // MARK: - Input bar

    private var composerArea: some View {
        VStack(spacing: 0) {
            Group {
                if isVoiceTypingEnabled {
                    voiceTypingPanel
                } else {
                    inputBar
                }
            }

            if showEmojiPicker {
                emojiPickerPanel
            }
        }
        .onChange(of: settings.voiceTypingEnabled) { _, isEnabled in
            if !isEnabled {
                isVoiceTypingEnabled = false
            }
        }
    }

    private var inputBar: some View {
        let canSend = !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let isEditing = editingMessageID != nil

        return VStack(spacing: 8) {
            if isEditing {
                HStack(spacing: 8) {
                    Image(systemName: "pencil")
                        .font(.system(size: settings.scaled(14), weight: .semibold))
                        .foregroundStyle(settings.darkGreenColor)
                    Text("Editing message")
                        .font(.system(size: settings.scaled(14), weight: .medium))
                        .foregroundStyle(settings.darkGreenColor)
                    Spacer()
                    Button {
                        cancelEditing()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: settings.scaled(18)))
                            .foregroundStyle(settings.secondaryTextColor)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 4)
            }

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    TextField("Message...", text: $messageText, axis: .vertical)
                        .font(.system(size: settings.scaled(16)))
                        .lineLimit(1...4)
                        .focused($isComposerFocused)
                        .submitLabel(isEditing ? .done : .send)
                        .onSubmit {
                            submitComposer()
                        }
                        .onChange(of: isComposerFocused) { _, focused in
                            if focused { showEmojiPicker = false }
                        }

                    Button {
                        toggleEmojiPicker()
                    } label: {
                        Image(systemName: showEmojiPicker ? "keyboard" : "face.smiling")
                            .font(.system(size: settings.scaled(showEmojiPicker ? 22 : 28)))
                            .foregroundStyle(settings.secondaryTextColor)
                            .frame(width: settings.scaled(44), height: settings.scaled(44))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showEmojiPicker ? "Switch to keyboard" : "Emoji picker")

                    if settings.voiceTypingEnabled && !isEditing {
                        Button {
                            isVoiceTypingEnabled = true
                        } label: {
                            Image(systemName: "mic")
                                .font(.system(size: settings.scaled(20)))
                                .foregroundStyle(settings.secondaryTextColor)
                        }
                        .buttonStyle(.plain)
                    }

                }
                .padding(.horizontal, 14)
                .frame(minHeight: settings.scaled(46))
                .background(settings.controlFillColor)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(settings.extraContrast ? .black : Color.black.opacity(0.2), lineWidth: settings.borderLineWidth))

                Button {
                    submitComposer()
                } label: {
                    Image(systemName: isEditing ? "checkmark.circle.fill" : "arrow.up.circle.fill")
                        .font(.system(size: settings.scaled(32)))
                        .foregroundStyle(canSend ? settings.darkGreenColor : settings.secondaryTextColor)
                }
                .disabled(!canSend)
                .buttonStyle(.plain)
                .accessibilityLabel(isEditing ? "Save edit" : "Send message")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(settings.controlFillColor)
    }

    // MARK: - Emoji picker

    /// A custom, larger-than-the-system-keyboard emoji grid — replaces the
    /// small native emoji keyboard so emoji are easier to see and tap.
    private var emojiPickerPanel: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        return ScrollView(showsIndicators: false) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(quickEmojis, id: \.self) { emoji in
                    Button {
                        messageText += emoji
                    } label: {
                        Text(emoji)
                            .font(.system(size: 32))
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Insert \(emoji) emoji")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(height: 260)
        .background(settings.controlFillColor)
    }

    private var voiceTypingPanel: some View {
        VStack(spacing: 22) {
            VStack(spacing: 18) {
                Text(recorder.isRecording ? "LISTENING..." : "TAP MIC TO START")
                    .font(.system(size: settings.scaled(16), weight: .medium))
                    .tracking(3)
                    .foregroundStyle(settings.secondaryTextColor)

                Text(recorder.formattedDuration)
                    .font(.system(size: settings.scaled(30), weight: .semibold))
                    .foregroundStyle(settings.titleColor)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                if !recorder.transcribedText.isEmpty {
                    Text(recorder.transcribedText)
                        .font(.system(size: settings.scaled(16)))
                        .foregroundStyle(.black)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(settings.cardFillColor)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.black.opacity(0.1), lineWidth: settings.borderLineWidth)
                        )
                }

                voiceWaveform

                Button {
                    if recorder.isRecording {
                        recorder.stopRecording()
                    } else {
                        recorder.startRecording()
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(settings.darkGreenColor.opacity(0.16))
                            .frame(width: 116, height: 116)

                        Circle()
                            .fill(recorder.isRecording ? Color(red: 0.78, green: 0.16, blue: 0.12) : settings.darkGreenColor)
                            .frame(width: 94, height: 94)
                            .overlay(
                                Image(systemName: recorder.isRecording ? "stop.fill" : "mic")
                                    .font(.system(size: settings.scaled(34), weight: .medium))
                                    .foregroundStyle(.white)
                            )
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Start recording")
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)

            HStack(spacing: 0) {
                voiceActionButton(title: "Cancel", icon: nil, color: .red) {
                    recorder.cancelRecording()
                    isVoiceTypingEnabled = false
                }

                voiceActionButton(title: "Keyboard", icon: "keyboard", color: .black) {
                    let text = recorder.transcribedText
                    recorder.cancelRecording()
                    isVoiceTypingEnabled = false
                    if !text.isEmpty { messageText = text }
                }

                voiceActionButton(title: "Send", icon: nil, color: settings.darkGreenColor) {
                    sendVoiceAsText()
                }
            }
            .background(settings.controlFillColor)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.black.opacity(0.15), lineWidth: settings.borderLineWidth)
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(settings.controlFillColor.opacity(0.85))
        .onAppear {
            recorder.startRecording()
        }
    }

    private var voiceWaveform: some View {
        HStack(alignment: .center, spacing: 7) {
            ForEach(Array(recorder.audioLevels.enumerated()), id: \.offset) { _, height in
                Capsule()
                    .fill(settings.darkGreenColor)
                    .frame(width: 5, height: settings.scaled(height))
                    .animation(.easeOut(duration: 0.08), value: height)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .accessibilityHidden(true)
    }

    private func voiceActionButton(title: String, icon: String?, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: settings.scaled(18), weight: .medium))
                }
                Text(title)
                    .font(.system(size: settings.scaled(18), weight: .semibold))
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
        }
        .buttonStyle(.plain)
    }

    private func submitComposer() {
        if editingMessageID != nil {
            saveEdit()
        } else {
            sendMessage()
        }
    }

    private func toggleEmojiPicker() {
        if showEmojiPicker {
            // Already showing the emoji picker — return to the normal keyboard.
            showEmojiPicker = false
            isComposerFocused = true
        } else {
            isComposerFocused = false
            showEmojiPicker = true
        }
    }

    private func sendMessage() {
        let trimmedMessage = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMessage.isEmpty else { return }

        let senderName = accountStore.currentAccount.name
        let senderUID = accountStore.currentAccount.firebaseUID ?? firebase.currentUID ?? ""

        let msgData = ChatMessageData(
            senderUID: senderUID,
            senderName: senderName,
            text: trimmedMessage
        )

        Task {
            try? await firebase.sendMessage(groupID: group.id.uuidString, message: msgData)
        }

        messageText = ""
    }

    private func startEditing(_ message: ChatMessage) {
        guard message.isMe else { return }
        editingMessageID = message.id
        messageText = message.text
    }

    private func cancelEditing() {
        editingMessageID = nil
        messageText = ""
    }

    private func saveEdit() {
        guard let id = editingMessageID,
              let index = messages.firstIndex(where: { $0.id == id }) else { return }
        guard messages[index].isMe else {
            cancelEditing()
            return
        }
        let trimmed = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        messages[index].text = trimmed
        messages[index].isEdited = true

        if let fbKey = messages[index].firebaseKey {
            Task {
                try? await firebase.updateMessage(groupID: group.id.uuidString, messageID: fbKey, newText: trimmed)
            }
        }

        editingMessageID = nil
        messageText = ""
    }

    private func deleteMessage() {
        guard let message = messageToDelete else { return }
        if message.isMe {
            if let fbKey = message.firebaseKey {
                Task {
                    try? await firebase.deleteMessage(groupID: group.id.uuidString, messageID: fbKey)
                }
            }
            messages.removeAll { $0.id == message.id }
            if editingMessageID == message.id { cancelEditing() }
        }
        messageToDelete = nil
    }

    private func sendVoiceAsText() {
        let text = recorder.transcribedText.trimmingCharacters(in: .whitespacesAndNewlines)
        recorder.stopRecording()

        guard !text.isEmpty else {
            recorder.cancelRecording()
            isVoiceTypingEnabled = false
            return
        }

        let senderName = accountStore.currentAccount.name
        let senderUID = accountStore.currentAccount.firebaseUID ?? firebase.currentUID ?? ""

        let msgData = ChatMessageData(
            senderUID: senderUID,
            senderName: senderName,
            text: text
        )

        Task {
            try? await firebase.sendMessage(groupID: group.id.uuidString, message: msgData)
        }

        isVoiceTypingEnabled = false
    }

    private func uploadTaskImage(_ image: UIImage, description: String, taskPrompt: String) {
        guard !isUploadingTaskImage else { return }
        isUploadingTaskImage = true

        let senderUID = accountStore.currentAccount.firebaseUID ?? firebase.currentUID ?? ""
        let senderName = accountStore.currentAccount.name
        Task {
            do {
                try await firebase.shareTaskImage(
                    groupID: group.id.uuidString,
                    taskPrompt: taskPrompt,
                    image: image,
                    description: description,
                    senderUID: senderUID,
                    senderName: senderName
                )
                accountStore.markTaskCompleted(prompt: taskPrompt)
                isUploadingTaskImage = false
            } catch {
                isUploadingTaskImage = false
                taskImageError = error.localizedDescription
            }
        }
    }

    // MARK: - Firebase observer

    private func startFirebaseObserver() {
        let groupID = group.id.uuidString
        let currentUID = accountStore.currentAccount.firebaseUID ?? firebase.currentUID

        firebaseObserverHandle = firebase.observeMessages(groupID: groupID) { msgData in
            let alreadyExists = messages.contains { $0.firebaseKey == msgData.id }
            guard !alreadyExists else { return }

            var chatMsg = msgData.toChatMessage(currentUID: currentUID)
            chatMsg.firebaseKey = msgData.id
            messages.append(chatMsg)
        }

        firebaseChangeHandle = firebase.observeMessageChanges(groupID: groupID) { msgData in
            guard let index = messages.firstIndex(where: { $0.firebaseKey == msgData.id }) else { return }
            messages[index].text = msgData.text
            messages[index].isEdited = msgData.isEdited
        }

        firebaseRemoveHandle = firebase.observeMessageRemovals(groupID: groupID) { removedKey in
            messages.removeAll { $0.firebaseKey == removedKey }
        }

        taskPostsObserverHandle = firebase.observeTaskImagePosts(groupID: groupID) { post in
            guard !taskImagePosts.contains(where: { $0.id == post.id }) else { return }
            taskImagePosts.append(post)
        }
    }

    private func stopFirebaseObserver() {
        let groupID = group.id.uuidString
        if let handle = firebaseObserverHandle {
            firebase.removeMessagesObserver(groupID: groupID, handle: handle)
            firebaseObserverHandle = nil
        }
        if let handle = firebaseChangeHandle {
            firebase.removeMessagesObserver(groupID: groupID, handle: handle)
            firebaseChangeHandle = nil
        }
        if let handle = firebaseRemoveHandle {
            firebase.removeMessagesObserver(groupID: groupID, handle: handle)
            firebaseRemoveHandle = nil
        }
        if let handle = taskPostsObserverHandle {
            firebase.removeTaskImagePostsObserver(groupID: groupID, handle: handle)
            taskPostsObserverHandle = nil
        }
    }
}

struct AccessCollageView: View {
    let items: [CollageItem]
    var onBack: () -> Void

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    if let heroItem = items.first {
                        collageTile(for: heroItem)
                            .frame(height: heroItem.height)
                    }

                    if items.count > 1 {
                        LazyVGrid(columns: columns, spacing: 20) {
                            ForEach(Array(items.dropFirst())) { item in
                                collageTile(for: item)
                                    .frame(height: item.height)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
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

    private var columns: [GridItem] {
        [
            GridItem(.flexible(), spacing: 20, alignment: .top),
            GridItem(.flexible(), spacing: 20, alignment: .top)
        ]
    }

    private var topBar: some View {
        ZStack {
            Text("Memory Wall")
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
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 52)
        .background(settings.controlFillColor)
    }

    @ViewBuilder
    private func collageTile(for item: CollageItem) -> some View {
        Group {
            if let localPhoto = item.localPhoto {
                Image(uiImage: localPhoto)
                    .resizable()
                    .scaledToFill()
            } else if let imageURL = item.imageURL {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure(_):
                        collagePlaceholder(title: item.title)
                    case .empty:
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(settings.mutedFillColor)
                            ProgressView()
                                .tint(settings.darkGreenColor)
                        }
                    @unknown default:
                        collagePlaceholder(title: item.title)
                    }
                }
            } else {
                collagePlaceholder(title: item.title)
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func collagePlaceholder(title: String) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [settings.decorativeGreen, settings.decorativePeach],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Text(title)
                .font(.system(size: settings.scaled(16), weight: .semibold))
                .foregroundStyle(.white)
                .padding(16)
        }
    }
}

// MARK: - Weekly task view

struct WeeklyTaskView: View {
    let task: WeeklyTask
    let group: GroupItem
    let taskImagePosts: [TaskImagePost]
    var onBack: () -> Void
    var onShare: (UIImage, String) -> Void

    @EnvironmentObject private var settings: AppSettings
    @FocusState private var isDescriptionFieldFocused: Bool
    @State private var takenPhoto: UIImage?
    @State private var showCamera = false
    @State private var showPhotoLibrary = false
    @State private var photoDescription = ""
    @State private var showCameraUnavailableAlert = false
    @State private var selectedSubmission: TaskImagePost?

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    if let photo = takenPhoto {
                        photoResultView(photo)
                    } else {
                        taskPromptView
                    }

                    teamProgressSection
                        .padding(.top, 24)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                isDescriptionFieldFocused = false
            }
        }
        .background(
            LinearGradient(
                colors: settings.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .sheet(isPresented: $showCamera) {
            ImagePickerView(image: $takenPhoto, sourceType: .camera)
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showPhotoLibrary) {
            ImagePickerView(image: $takenPhoto, sourceType: .photoLibrary)
                .ignoresSafeArea()
        }
        .alert("Camera unavailable", isPresented: $showCameraUnavailableAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This device does not have a camera available right now.")
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        ZStack {
            Text("Task")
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
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 52)
        .background(settings.controlFillColor)
    }

    // MARK: - Task prompt (before photo)

    private var taskPromptView: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: task.imageColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(height: 220)
                .frame(maxWidth: .infinity)
                .overlay(
                    Image(systemName: task.imageIcon)
                        .font(.system(size: settings.scaled(56)))
                        .foregroundStyle(.white.opacity(0.5))
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            Text(task.prompt)
                .font(.system(size: settings.scaled(20), weight: .semibold))
                .foregroundStyle(.black)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 20)

            Button {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    showCamera = true
                } else {
                    showCameraUnavailableAlert = true
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: settings.scaled(18)))
                    Text("Take a photo")
                        .font(.system(size: settings.scaled(18), weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(settings.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 20)

            Button {
                showPhotoLibrary = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: settings.scaled(18)))
                    Text("Take photo from gallery")
                        .font(.system(size: settings.scaled(18), weight: .semibold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(settings.cardFillColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(settings.extraContrast ? .black : Color.black.opacity(0.15), lineWidth: settings.borderLineWidth)
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 12)

        }
    }

    // MARK: - Photo result (after taking photo)

    private func photoResultView(_ photo: UIImage) -> some View {
        VStack(spacing: 14) {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Text("Add a short description")
                    .font(.system(size: settings.scaled(15), weight: .semibold))
                    .foregroundStyle(.black)

                TextField("Write something about this photo", text: $photoDescription, axis: .vertical)
                    .font(.system(size: settings.scaled(16)))
                    .lineLimit(2...4)
                    .focused($isDescriptionFieldFocused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(settings.cardFillColor)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(settings.extraContrast ? .black : Color.black.opacity(0.15), lineWidth: settings.borderLineWidth)
                    )
            }

            Button {
                onShare(photo, photoDescription.trimmingCharacters(in: .whitespacesAndNewlines))
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: settings.scaled(17)))
                    Text("Share with team")
                        .font(.system(size: settings.scaled(18), weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(settings.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {} label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: settings.scaled(17)))
                    Text("Download photo")
                        .font(.system(size: settings.scaled(17), weight: .semibold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(settings.cardFillColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(settings.extraContrast ? .black : Color.black.opacity(0.15), lineWidth: settings.borderLineWidth)
                )
            }
            .buttonStyle(.plain)

            Button {
                takenPhoto = nil
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: settings.scaled(17)))
                    Text("Try again")
                        .font(.system(size: settings.scaled(17), weight: .semibold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(settings.cardFillColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(settings.extraContrast ? .black : Color.black.opacity(0.15), lineWidth: settings.borderLineWidth)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Team progress

    private var taskSubmissions: [TaskImagePost] {
        let week = Calendar.autoupdatingCurrent.dateInterval(of: .weekOfYear, for: Date())
        return taskImagePosts
            .filter {
                $0.taskPrompt == task.prompt
                    && (week?.contains(Date(timeIntervalSince1970: $0.timestamp)) ?? false)
            }
            .sorted { $0.timestamp > $1.timestamp }
    }

    private var completedMemberCount: Int {
        Set(taskSubmissions.map(\.senderUID)).count
    }

    private var teamProgressSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Team progress")
                .font(.system(size: settings.scaled(17), weight: .semibold))
                .foregroundStyle(.black)

            HStack(spacing: 8) {
                Circle()
                    .fill(settings.darkGreenColor)
                    .frame(width: 10, height: 10)
                Text("\(min(group.joinedCount, completedMemberCount)) of \(group.joinedCount) members completed")
                    .font(.system(size: settings.scaled(14)))
                    .foregroundStyle(settings.secondaryTextColor)
            }

            if taskSubmissions.isEmpty {
                Text("No one has shared yet. Be the first!")
                    .font(.system(size: settings.scaled(15)))
                    .foregroundStyle(settings.secondaryTextColor)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(taskSubmissions) { submission in
                        Button {
                            selectedSubmission = submission
                        } label: {
                            submissionCard(submission)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $selectedSubmission) { submission in
            submissionDetailView(submission)
        }
    }

    private func submissionCard(_ submission: TaskImagePost) -> some View {
        VStack(spacing: 0) {
            remoteSubmissionImage(submission)
                .frame(height: 130)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 14))

            HStack(spacing: 8) {
                Circle()
                    .fill(memberColor(for: submission.senderUID))
                    .frame(width: 24, height: 24)
                    .overlay(
                        Text(String(submission.senderName.prefix(1)).uppercased())
                            .font(.system(size: settings.scaled(11), weight: .semibold))
                            .foregroundStyle(.white)
                    )
                Text("\(submission.senderName)'s Photo")
                    .font(.system(size: settings.scaled(13), weight: .medium))
                    .foregroundStyle(.black)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
        }
        .background(settings.cardFillColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(settings.extraContrast ? .black : Color.black.opacity(0.1), lineWidth: settings.borderLineWidth)
        )
    }

    private func submissionDetailView(_ submission: TaskImagePost) -> some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    selectedSubmission = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.gray.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(memberColor(for: submission.senderUID))
                            .frame(width: 44, height: 44)
                            .overlay(
                                Text(String(submission.senderName.prefix(1)).uppercased())
                                    .font(.system(size: settings.scaled(18), weight: .semibold))
                                    .foregroundStyle(.white)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(submission.senderName)
                                .font(.system(size: settings.scaled(18), weight: .semibold))
                                .foregroundStyle(.black)
                            Text(Date(timeIntervalSince1970: submission.timestamp).formatted(date: .abbreviated, time: .shortened))
                                .font(.system(size: settings.scaled(14)))
                                .foregroundStyle(Color.gray)
                        }
                        Spacer()
                    }

                    remoteSubmissionImage(submission)
                        .frame(height: 280)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if !submission.description.isEmpty {
                        Text("\"\(submission.description)\"")
                            .font(.system(size: settings.scaled(17)))
                            .foregroundStyle(.black)
                            .italic()
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }

                    Text(task.prompt)
                        .font(.system(size: settings.scaled(14)))
                        .foregroundStyle(Color.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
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

    @ViewBuilder
    private func remoteSubmissionImage(_ submission: TaskImagePost) -> some View {
        AsyncImage(url: URL(string: submission.imageURL)) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            case .failure:
                ZStack {
                    settings.mutedFillColor
                    Image(systemName: "photo.badge.exclamationmark")
                        .font(.system(size: settings.scaled(36)))
                        .foregroundStyle(settings.secondaryTextColor)
                }
            case .empty:
                ZStack {
                    settings.mutedFillColor
                    ProgressView().tint(settings.darkGreenColor)
                }
            @unknown default:
                settings.mutedFillColor
            }
        }
        .clipped()
    }

    private func memberColor(for uid: String) -> Color {
        let palette = teamMembers.map(\.color)
        let scalarTotal = uid.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[scalarTotal % palette.count]
    }
}

private struct ImagePickerView: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    let sourceType: UIImagePickerController.SourceType
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        if sourceType == .camera {
            picker.cameraCaptureMode = .photo
        }
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePickerView

        init(parent: ImagePickerView) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.image = info[.originalImage] as? UIImage
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

#Preview {
    ChatThreadView(group: GroupItem.sampleGroups[0], messages: .constant([]), onBack: {})
        .environmentObject(AppSettings())
        .environmentObject(TestAccountStore())
}
