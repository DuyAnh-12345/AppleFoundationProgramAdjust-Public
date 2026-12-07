//
//  FirebaseService.swift
//  AppleFoundationProgramAdjust
//
//  The app's single gateway to Firebase. Handles sign in / sign up
//  (Firebase Auth), reading and writing shared data (Realtime Database),
//  and photo uploads (Storage). The "observe" methods register live
//  listeners so a change made on one device shows up on every other
//  device within moments; each returns a handle used to stop listening.
//  The structs in the second half of the file convert between Swift
//  values and the [String: Any] dictionaries Firebase stores.
//

import Combine
import FirebaseAuth
import FirebaseDatabase
import FirebaseStorage
import Foundation
import SwiftUI
import UIKit

@MainActor
final class FirebaseService: ObservableObject {
    static let shared = FirebaseService()

    @Published var firebaseUser: FirebaseAuth.User?
    @Published var isSignedIn = false

    private let db = Database.database().reference()
    private var authHandle: AuthStateDidChangeListenerHandle?

    init() {
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.firebaseUser = user
                self?.isSignedIn = user != nil
            }
        }
    }

    deinit {
        if let handle = authHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }

    // MARK: - Auth

    func signUp(email: String, password: String) async throws -> FirebaseAuth.User {
        let result = try await Auth.auth().createUser(withEmail: email, password: password)
        return result.user
    }

    func logIn(email: String, password: String) async throws -> FirebaseAuth.User {
        let result = try await Auth.auth().signIn(withEmail: email, password: password)
        return result.user
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }

    var currentUID: String? {
        Auth.auth().currentUser?.uid
    }

    // MARK: - User Profile

    func saveUserProfile(_ profile: UserProfile) async throws {
        let data = profile.toDictionary()
        try await db.child("users").child(profile.uid).setValue(data)
    }

    func fetchUserProfile(uid: String) async throws -> UserProfile? {
        let snapshot = try await db.child("users").child(uid).getData()
        guard let dict = snapshot.value as? [String: Any] else { return nil }
        return UserProfile(uid: uid, dictionary: dict)
    }

    func observeUserProfile(uid: String, onChange: @escaping (UserProfile?) -> Void) -> UInt {
        let handle = db.child("users").child(uid).observe(.value) { snapshot in
            guard let dict = snapshot.value as? [String: Any] else {
                onChange(nil)
                return
            }
            onChange(UserProfile(uid: uid, dictionary: dict))
        }
        return handle
    }

    func removeObserver(at path: String, handle: UInt) {
        db.child(path).removeObserver(withHandle: handle)
    }

    // MARK: - Chat Messages

    func sendMessage(groupID: String, message: ChatMessageData) async throws {
        let ref = db.child("messages").child(groupID).childByAutoId()
        try await ref.setValue(message.toDictionary())
    }

    func observeMessages(groupID: String, onMessage: @escaping (ChatMessageData) -> Void) -> UInt {
        let handle = db.child("messages").child(groupID)
            .queryOrdered(byChild: "timestamp")
            .observe(.childAdded) { snapshot in
                guard let dict = snapshot.value as? [String: Any] else { return }
                if let msg = ChatMessageData(id: snapshot.key, dictionary: dict) {
                    onMessage(msg)
                }
            }
        return handle
    }

    func observeMessageChanges(groupID: String, onChange: @escaping (ChatMessageData) -> Void) -> UInt {
        db.child("messages").child(groupID).observe(.childChanged) { snapshot in
            guard let dict = snapshot.value as? [String: Any] else { return }
            if let msg = ChatMessageData(id: snapshot.key, dictionary: dict) {
                onChange(msg)
            }
        }
    }

    func observeMessageRemovals(groupID: String, onRemove: @escaping (String) -> Void) -> UInt {
        db.child("messages").child(groupID).observe(.childRemoved) { snapshot in
            onRemove(snapshot.key)
        }
    }

    func removeMessagesObserver(groupID: String, handle: UInt) {
        db.child("messages").child(groupID).removeObserver(withHandle: handle)
    }

    // MARK: - Task image posts

    /// Compresses a task photo, uploads it to Storage, then publishes its
    /// metadata to Realtime Database. Publishing last prevents other members
    /// from observing a post whose image is not available yet.
    func shareTaskImage(
        groupID: String,
        taskPrompt: String,
        image: UIImage,
        description: String,
        senderUID: String,
        senderName: String
    ) async throws {
        guard !senderUID.isEmpty else { throw TaskImagePostError.notSignedIn }
        guard let jpeg = image.compressedJPEG() else { throw TaskImagePostError.compressionFailed }

        let postID = db.child("taskPosts").child(groupID).childByAutoId().key ?? UUID().uuidString
        let storagePath = "task-images/\(groupID)/\(postID).jpg"
        let storageRef = Storage.storage().reference().child(storagePath)
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        metadata.customMetadata = ["ownerUID": senderUID, "groupID": groupID]

        _ = try await storageRef.putDataAsync(jpeg, metadata: metadata)

        do {
            let downloadURL = try await storageRef.downloadURL()
            let post = TaskImagePost(
                id: postID,
                senderUID: senderUID,
                senderName: senderName,
                taskPrompt: taskPrompt,
                imageURL: downloadURL.absoluteString,
                description: description,
                timestamp: Date().timeIntervalSince1970,
                storagePath: storagePath
            )
            try await db.child("taskPosts").child(groupID).child(postID).setValue(post.toDictionary())
        } catch {
            // Avoid leaving an orphaned object when the database write fails.
            try? await storageRef.delete()
            throw error
        }
    }

    func observeTaskImagePosts(
        groupID: String,
        onAdded: @escaping (TaskImagePost) -> Void
    ) -> UInt {
        db.child("taskPosts").child(groupID)
            .queryOrdered(byChild: "timestamp")
            .observe(.childAdded) { snapshot in
                guard let dict = snapshot.value as? [String: Any],
                      let post = TaskImagePost(id: snapshot.key, dictionary: dict) else { return }
                onAdded(post)
            }
    }

    func removeTaskImagePostsObserver(groupID: String, handle: UInt) {
        db.child("taskPosts").child(groupID).removeObserver(withHandle: handle)
    }

    func deleteMessage(groupID: String, messageID: String) async throws {
        try await db.child("messages").child(groupID).child(messageID).removeValue()
    }

    func updateMessage(groupID: String, messageID: String, newText: String) async throws {
        try await db.child("messages").child(groupID).child(messageID).updateChildValues([
            "text": newText,
            "isEdited": true
        ])
    }

    // MARK: - User Preferences / Settings

    func saveUserSettings(uid: String, settings: UserSettingsData) async throws {
        try await db.child("settings").child(uid).setValue(settings.toDictionary())
    }

    func fetchUserSettings(uid: String) async throws -> UserSettingsData? {
        let snapshot = try await db.child("settings").child(uid).getData()
        guard let dict = snapshot.value as? [String: Any] else { return nil }
        return UserSettingsData(dictionary: dict)
    }

    func observeUserSettings(uid: String, onChange: @escaping (UserSettingsData?) -> Void) -> UInt {
        let handle = db.child("settings").child(uid).observe(.value) { snapshot in
            guard let dict = snapshot.value as? [String: Any] else {
                onChange(nil)
                return
            }
            onChange(UserSettingsData(dictionary: dict))
        }
        return handle
    }

    // MARK: - Group Membership

    func saveJoinedGroups(uid: String, groupIDs: [String]) async throws {
        try await db.child("joinedGroups").child(uid).setValue(groupIDs)
    }

    func fetchJoinedGroups(uid: String) async throws -> [String] {
        let snapshot = try await db.child("joinedGroups").child(uid).getData()
        return snapshot.value as? [String] ?? []
    }

    func observeJoinedGroups(uid: String, onChange: @escaping ([String]) -> Void) -> UInt {
        let handle = db.child("joinedGroups").child(uid).observe(.value) { snapshot in
            onChange(snapshot.value as? [String] ?? [])
        }
        return handle
    }

    func removeJoinedGroupsObserver(uid: String, handle: UInt) {
        db.child("joinedGroups").child(uid).removeObserver(withHandle: handle)
    }

    // MARK: - Custom Groups

    func saveGroup(_ data: GroupData) async throws {
        try await db.child("groups").child(data.id).setValue(data.toDictionary())
    }

    func uploadGroupPhoto(groupID: String, image: UIImage) async throws -> URL {
        guard let authenticatedUID = currentUID, !authenticatedUID.isEmpty else {
            throw TaskImagePostError.notSignedIn
        }
        guard let jpeg = image.compressedJPEG(maxDimension: 1600, quality: 0.78) else {
            throw TaskImagePostError.compressionFailed
        }

        let storagePath = "group-images/\(groupID)/cover.jpg"
        let storageRef = Storage.storage().reference().child(storagePath)
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        metadata.customMetadata = ["ownerUID": authenticatedUID, "groupID": groupID]

        _ = try await storageRef.putDataAsync(jpeg, metadata: metadata)
        let url = try await storageRef.downloadURL()
        try await db.child("groups").child(groupID).updateChildValues([
            "groupPhotoURL": url.absoluteString
        ])
        return url
    }

    /// Permanently removes a group and its shared content. Only the first
    /// member (the owner established when the group was created) may delete it.
    func deleteGroup(groupID: String, legacyOwnerUID: String? = nil) async throws {
        guard let authenticatedUID = currentUID, !authenticatedUID.isEmpty else {
            throw TaskImagePostError.notSignedIn
        }

        let groupSnapshot = try await db.child("groups").child(groupID).getData()
        guard let groupValue = groupSnapshot.value as? [String: Any],
              let memberUIDs = groupValue["memberUIDs"] as? [String],
              let storedOwnerUID = (groupValue["ownerUID"] as? String) ?? memberUIDs.first,
              storedOwnerUID == authenticatedUID || storedOwnerUID == legacyOwnerUID else {
            throw NSError(
                domain: "GroupDeletion",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "Only the group owner can delete this group."]
            )
        }

        var updates: [String: Any] = [
            "groups/\(groupID)": NSNull(),
            "messages/\(groupID)": NSNull(),
            "taskPosts/\(groupID)": NSNull()
        ]

        for memberUID in memberUIDs {
            let joinedSnapshot = try await db.child("joinedGroups").child(memberUID).getData()
            let joinedGroups = (joinedSnapshot.value as? [String] ?? []).filter { $0 != groupID }
            updates["joinedGroups/\(memberUID)"] = joinedGroups
        }

        do {
            try await Storage.storage()
                .reference()
                .child("group-images/\(groupID)/cover.jpg")
                .delete()
        } catch {
            let storageError = error as NSError
            guard storageError.domain == StorageErrorDomain,
                  storageError.code == StorageErrorCode.objectNotFound.rawValue else {
                throw error
            }
        }

        try await db.updateChildValues(updates)
    }

    func fetchAllGroups() async throws -> [GroupData] {
        let snapshot = try await db.child("groups").getData()
        guard let dict = snapshot.value as? [String: Any] else { return [] }
        return dict.compactMap { key, value in
            guard let groupDict = value as? [String: Any] else { return nil }
            return GroupData(id: key, dictionary: groupDict)
        }
    }

    func observeNewGroups(onAdded: @escaping (GroupData) -> Void) -> UInt {
        db.child("groups").observe(.childAdded) { snapshot in
            guard let dict = snapshot.value as? [String: Any] else { return }
            if let group = GroupData(id: snapshot.key, dictionary: dict) {
                onAdded(group)
            }
        }
    }

    func observeGroupChanges(onChange: @escaping (GroupData) -> Void) -> UInt {
        db.child("groups").observe(.childChanged) { snapshot in
            guard let dict = snapshot.value as? [String: Any] else { return }
            if let group = GroupData(id: snapshot.key, dictionary: dict) {
                onChange(group)
            }
        }
    }

    func removeGroupsObserver(handle: UInt) {
        db.child("groups").removeObserver(withHandle: handle)
    }

    /// Joins or leaves a group inside a Firebase transaction, so two people
    /// tapping Join at the same moment can't both take the last spot or
    /// corrupt the member count.
    func updateGroupMembership(
        groupID: String,
        uid: String,
        shouldJoin: Bool,
        pointDelta: Int,
        fallback: GroupData
    ) async throws -> GroupData? {
        let ref = db.child("groups").child(groupID)

        return try await withCheckedThrowingContinuation { continuation in
            ref.runTransactionBlock({ currentData in
                var value = currentData.value as? [String: Any] ?? fallback.toDictionary()
                var memberUIDs = value["memberUIDs"] as? [String] ?? []
                var memberCount = value["memberCount"] as? Int ?? fallback.memberCount
                var points = value["points"] as? Int ?? fallback.points
                let maxMembers = value["maxMembers"] as? Int ?? fallback.maxMembers
                let isCurrentlyJoined = memberUIDs.contains(uid)

                if shouldJoin {
                    guard !isCurrentlyJoined, memberCount < maxMembers else {
                        return TransactionResult.success(withValue: currentData)
                    }
                    memberUIDs.append(uid)
                    memberCount += 1
                    points += pointDelta
                } else {
                    guard isCurrentlyJoined else {
                        return TransactionResult.success(withValue: currentData)
                    }
                    memberUIDs.removeAll { $0 == uid }
                    memberCount = max(0, memberCount - 1)
                    points = max(0, points - pointDelta)
                }

                value["memberUIDs"] = memberUIDs
                value["memberCount"] = memberCount
                value["points"] = points
                currentData.value = value
                return TransactionResult.success(withValue: currentData)
            }, andCompletionBlock: { error, _, snapshot in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                guard
                    let snapshot,
                    let dict = snapshot.value as? [String: Any]
                else {
                    continuation.resume(returning: nil)
                    return
                }

                continuation.resume(returning: GroupData(id: groupID, dictionary: dict))
            })
        }
    }

    /// Removes a member only when the requesting UID is the first member UID,
    /// which is the group owner established when the group is created.
    func removeGroupMember(groupID: String, memberUID: String, requestedBy ownerUID: String) async throws -> Bool {
        let ref = db.child("groups").child(groupID)

        return try await withCheckedThrowingContinuation { continuation in
            ref.runTransactionBlock({ currentData in
                guard var value = currentData.value as? [String: Any],
                      var memberUIDs = value["memberUIDs"] as? [String],
                      memberUIDs.first == ownerUID,
                      memberUID != ownerUID,
                      memberUIDs.contains(memberUID) else {
                    return TransactionResult.abort()
                }

                memberUIDs.removeAll { $0 == memberUID }
                value["memberUIDs"] = memberUIDs
                value["memberCount"] = memberUIDs.count
                currentData.value = value
                return TransactionResult.success(withValue: currentData)
            }, andCompletionBlock: { error, committed, _ in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: committed)
                }
            })
        }
    }
}

// MARK: - Data Models

struct UserProfile {
    let uid: String
    var name: String
    var email: String
    var memberSince: String
    var interests: [String]
    var score: Int
    var groupsCreated: Int
    var interestUpdates: Int
    var hasSeenHomeTour: Bool
    var hasSeenChatTour: Bool
    var hasSeenScoreTour: Bool
    var hasSeenProfileTour: Bool
    var hasSeenCreateGroupTour: Bool
    var completedTaskPrompts: [String]

    init(uid: String, name: String, email: String, memberSince: String,
         interests: [String] = [], score: Int = 0, groupsCreated: Int = 0,
         interestUpdates: Int = 0) {
        self.uid = uid
        self.name = name
        self.email = email
        self.memberSince = memberSince
        self.interests = interests
        self.score = score
        self.groupsCreated = groupsCreated
        self.interestUpdates = interestUpdates
        self.hasSeenHomeTour = false
        self.hasSeenChatTour = false
        self.hasSeenScoreTour = false
        self.hasSeenProfileTour = false
        self.hasSeenCreateGroupTour = false
        self.completedTaskPrompts = []
    }

    init?(uid: String, dictionary dict: [String: Any]) {
        self.uid = uid
        guard let name = dict["name"] as? String,
              let email = dict["email"] as? String else { return nil }
        self.name = name
        self.email = email
        self.memberSince = dict["memberSince"] as? String ?? ""
        self.interests = dict["interests"] as? [String] ?? []
        self.score = dict["score"] as? Int ?? 0
        self.groupsCreated = dict["groupsCreated"] as? Int ?? 0
        self.interestUpdates = dict["interestUpdates"] as? Int ?? 0
        self.hasSeenHomeTour = dict["hasSeenHomeTour"] as? Bool ?? false
        self.hasSeenChatTour = dict["hasSeenChatTour"] as? Bool ?? false
        self.hasSeenScoreTour = dict["hasSeenScoreTour"] as? Bool ?? false
        self.hasSeenProfileTour = dict["hasSeenProfileTour"] as? Bool ?? false
        self.hasSeenCreateGroupTour = dict["hasSeenCreateGroupTour"] as? Bool ?? false
        self.completedTaskPrompts = dict["completedTaskPrompts"] as? [String] ?? []
    }

    func toDictionary() -> [String: Any] {
        [
            "name": name,
            "email": email,
            "memberSince": memberSince,
            "interests": interests,
            "score": score,
            "groupsCreated": groupsCreated,
            "interestUpdates": interestUpdates,
            "hasSeenHomeTour": hasSeenHomeTour,
            "hasSeenChatTour": hasSeenChatTour,
            "hasSeenScoreTour": hasSeenScoreTour,
            "hasSeenProfileTour": hasSeenProfileTour,
            "hasSeenCreateGroupTour": hasSeenCreateGroupTour,
            "completedTaskPrompts": completedTaskPrompts
        ]
    }
}

struct ChatMessageData {
    let id: String
    let senderUID: String
    let senderName: String
    var text: String
    let timestamp: Double
    var isEdited: Bool

    init(senderUID: String, senderName: String, text: String) {
        self.id = UUID().uuidString
        self.senderUID = senderUID
        self.senderName = senderName
        self.text = text
        self.timestamp = Date().timeIntervalSince1970
        self.isEdited = false
    }

    init?(id: String, dictionary dict: [String: Any]) {
        guard let senderUID = dict["senderUID"] as? String,
              let senderName = dict["senderName"] as? String,
              let text = dict["text"] as? String,
              let timestamp = dict["timestamp"] as? Double else { return nil }
        self.id = id
        self.senderUID = senderUID
        self.senderName = senderName
        self.text = text
        self.timestamp = timestamp
        self.isEdited = dict["isEdited"] as? Bool ?? false
    }

    func toDictionary() -> [String: Any] {
        [
            "senderUID": senderUID,
            "senderName": senderName,
            "text": text,
            "timestamp": timestamp,
            "isEdited": isEdited
        ]
    }

    func toChatMessage(currentUID: String?) -> ChatMessage {
        let date = Date(timeIntervalSince1970: timestamp)
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let timeString = formatter.string(from: date)

        return ChatMessage(
            sender: senderName,
            text: text,
            isMe: senderUID == currentUID,
            time: timeString,
            isEdited: isEdited,
            sentAt: date
        )
    }
}

struct TaskImagePost: Identifiable, Equatable {
    let id: String
    let senderUID: String
    let senderName: String
    let taskPrompt: String
    let imageURL: String
    let description: String
    let timestamp: Double
    let storagePath: String

    init(id: String, senderUID: String, senderName: String, taskPrompt: String,
         imageURL: String, description: String, timestamp: Double, storagePath: String) {
        self.id = id
        self.senderUID = senderUID
        self.senderName = senderName
        self.taskPrompt = taskPrompt
        self.imageURL = imageURL
        self.description = description
        self.timestamp = timestamp
        self.storagePath = storagePath
    }

    init?(id: String, dictionary dict: [String: Any]) {
        guard let senderUID = dict["senderUID"] as? String,
              let senderName = dict["senderName"] as? String,
              let imageURL = dict["imageURL"] as? String,
              let timestamp = dict["timestamp"] as? Double else { return nil }
        self.id = id
        self.senderUID = senderUID
        self.senderName = senderName
        self.taskPrompt = dict["taskPrompt"] as? String ?? "Task photo"
        self.imageURL = imageURL
        self.description = dict["description"] as? String ?? ""
        self.timestamp = timestamp
        self.storagePath = dict["storagePath"] as? String ?? ""
    }

    func toDictionary() -> [String: Any] {
        [
            "senderUID": senderUID,
            "senderName": senderName,
            "taskPrompt": taskPrompt,
            "imageURL": imageURL,
            "description": description,
            "timestamp": timestamp,
            "storagePath": storagePath
        ]
    }
}

enum TaskImagePostError: LocalizedError {
    case notSignedIn
    case compressionFailed

    var errorDescription: String? {
        switch self {
        case .notSignedIn: return "You must be signed in to share a task photo."
        case .compressionFailed: return "The selected photo could not be prepared for upload."
        }
    }
}

private extension UIImage {
    func compressedJPEG(maxDimension: CGFloat = 1600, quality: CGFloat = 0.72) -> Data? {
        let longestSide = max(size.width, size.height)
        guard longestSide > 0 else { return nil }
        let scale = min(1, maxDimension / longestSide)
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}

struct UserSettingsData {
    var textSize: Int
    var extraContrast: Bool
    var accountIsPrivate: Bool
    var voiceTypingEnabled: Bool
    var savedInterests: [String]

    init(textSize: Int = 2, extraContrast: Bool = false,
         accountIsPrivate: Bool = true, voiceTypingEnabled: Bool = false,
         savedInterests: [String] = []) {
        self.textSize = textSize
        self.extraContrast = extraContrast
        self.accountIsPrivate = accountIsPrivate
        self.voiceTypingEnabled = voiceTypingEnabled
        self.savedInterests = savedInterests
    }

    init(dictionary dict: [String: Any]) {
        self.textSize = dict["textSize"] as? Int ?? 2
        self.extraContrast = dict["extraContrast"] as? Bool ?? false
        self.accountIsPrivate = dict["accountIsPrivate"] as? Bool ?? true
        self.voiceTypingEnabled = dict["voiceTypingEnabled"] as? Bool ?? false
        self.savedInterests = dict["savedInterests"] as? [String] ?? []
    }

    func toDictionary() -> [String: Any] {
        [
            "textSize": textSize,
            "extraContrast": extraContrast,
            "accountIsPrivate": accountIsPrivate,
            "voiceTypingEnabled": voiceTypingEnabled,
            "savedInterests": savedInterests
        ]
    }
}

struct GroupData {
    let id: String
    let name: String
    let category: String
    let memberCount: Int
    let points: Int
    let imageColorsHex: [[Double]]
    let imageIcon: String
    let interests: [String]
    let maxMembers: Int
    let memberUIDs: [String]
    let groupPhotoURL: String?

    init(from group: GroupItem, memberUIDs: [String]? = nil) {
        self.id = group.id.uuidString
        self.name = group.name
        self.category = group.category
        self.memberCount = group.memberCount
        self.points = group.points
        self.imageColorsHex = group.imageColors.map { $0.rgbComponents }
        self.imageIcon = group.imageIcon
        self.interests = group.interests
        self.maxMembers = group.maxMembers
        self.memberUIDs = memberUIDs ?? group.memberUIDs
        self.groupPhotoURL = group.groupPhotoURL
    }

    init?(id: String, dictionary dict: [String: Any]) {
        guard let name = dict["name"] as? String,
              let category = dict["category"] as? String else { return nil }
        self.id = id
        self.name = name
        self.category = category
        self.memberCount = dict["memberCount"] as? Int ?? 1
        self.points = dict["points"] as? Int ?? 0
        self.imageColorsHex = dict["imageColorsHex"] as? [[Double]] ?? []
        self.imageIcon = dict["imageIcon"] as? String ?? "person.3.fill"
        self.interests = dict["interests"] as? [String] ?? [category]
        self.maxMembers = dict["maxMembers"] as? Int ?? 6
        self.memberUIDs = dict["memberUIDs"] as? [String] ?? []
        self.groupPhotoURL = dict["groupPhotoURL"] as? String
    }

    func toDictionary() -> [String: Any] {
        var dictionary: [String: Any] = [
            "name": name,
            "category": category,
            "memberCount": memberCount,
            "points": points,
            "imageColorsHex": imageColorsHex,
            "imageIcon": imageIcon,
            "interests": interests,
            "maxMembers": maxMembers,
            "memberUIDs": memberUIDs
        ]
        if let ownerUID = memberUIDs.first {
            dictionary["ownerUID"] = ownerUID
        }
        if let groupPhotoURL {
            dictionary["groupPhotoURL"] = groupPhotoURL
        }
        return dictionary
    }

    func toGroupItem(currentUID: String?) -> GroupItem? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        let colors = imageColorsHex.map { components -> Color in
            guard components.count >= 3 else { return .gray }
            return Color(red: components[0], green: components[1], blue: components[2])
        }
        return GroupItem(
            id: uuid,
            name: name,
            category: category,
            lastActive: "Just now",
            memberCount: memberCount,
            points: points,
            isJoined: memberUIDs.contains(currentUID ?? ""),
            imageColors: colors.isEmpty ? [.gray, .gray] : colors,
            imageIcon: imageIcon,
            groupPhotoURL: groupPhotoURL,
            interests: interests,
            maxMembers: maxMembers,
            memberUIDs: memberUIDs
        )
    }
}

extension Color {
    var rgbComponents: [Double] {
        var r: CGFloat = 0; var g: CGFloat = 0; var b: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: nil)
        return [Double(r), Double(g), Double(b)]
    }
}
