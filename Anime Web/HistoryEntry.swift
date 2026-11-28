//
//  HistoryEntry.swift
//  Anime Web
//

import Foundation

struct HistoryEntry: Identifiable, Codable, Equatable {
    let id = UUID()
    let url: URL
    let title: String
    let siteHost: String
    let date: Date
    var playbackPosition: Double = 0
}
