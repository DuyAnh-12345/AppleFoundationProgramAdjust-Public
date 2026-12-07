//
//  Interest.swift
//  AppleFoundationProgramAdjust
//
//  Describes one hobby/interest a user can pick (its name and the little
//  icon shown on its tile), and holds the full list of the ten interests
//  the app offers, from Cooking through Photography.
//

import Foundation

struct Interest: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let assetName: String?
}

extension Interest {
    static let all: [Interest] = [
        Interest(name: "Cooking", icon: "fork.knife", assetName: "Cooking Icon_"),
        Interest(name: "Travel", icon: "airplane", assetName: "Travel_"),
        Interest(name: "Gardening", icon: "leaf", assetName: "Gardening Icon"),
        Interest(name: "Wellness", icon: "camera.macro", assetName: "Wellness Icon"),
        Interest(name: "Music", icon: "music.note", assetName: "Music Icon"),
        Interest(name: "Faith & Community", icon: "hands.sparkles", assetName: "Faith & Community Icon"),
        Interest(name: "Sports", icon: "figure.run", assetName: "Sport Icon"),
        Interest(name: "Art", icon: "paintpalette", assetName: "Art Icon"),
        Interest(name: "Reading", icon: "book", assetName: "Reading Icon"),
        Interest(name: "Photography", icon: "camera", assetName: "Photography Icon")
    ]
}
