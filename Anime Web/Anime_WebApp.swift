//
//  Anime_WebApp.swift
//  Anime Web
//

import SwiftUI

@main
struct Anime_WebApp: App {
    init() {
        AdBlocker.shared.prepare()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
