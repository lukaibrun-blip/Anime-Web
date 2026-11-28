//
//  AnimeSite.swift
//  Anime Web
//

import Foundation

struct AnimeSite: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var address: String

    init(id: UUID = UUID(), name: String, address: String) {
        self.id = id
        self.name = name
        self.address = address
    }

    var url: URL? {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.hasPrefix("http://") && !text.hasPrefix("https://") {
            text = "https://" + text
        }
        guard let url = URL(string: text), url.host != nil else { return nil }
        return url
    }

    static let defaults: [AnimeSite] = [
        AnimeSite(name: "Animes Online CC", address: "https://animesonlinecc.to"),
        AnimeSite(name: "AnimeFire", address: "https://animefire.plus"),
        AnimeSite(name: "BetterAnime", address: "https://betteranime.net")
    ]
}
