//
//  AnimeSite.swift
//  Anime Web
//

import Foundation

enum SiteBlockingMode: String, Codable {
    case standard
    case strict
    case off

    var title: String {
        switch self {
        case .standard: return "Padrão"
        case .strict: return "Restrito"
        case .off: return "Desligado"
        }
    }
}

enum SiteCategory: String, Codable {
    case anime
    case movie
}

struct AnimeSite: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var address: String
    var isFavorite: Bool
    var blockingMode: SiteBlockingMode
    var category: SiteCategory

    init(id: UUID = UUID(), name: String, address: String, isFavorite: Bool = false, blockingMode: SiteBlockingMode = .standard, category: SiteCategory = .anime) {
        self.id = id
        self.name = name
        self.address = address
        self.isFavorite = isFavorite
        self.blockingMode = blockingMode
        self.category = category
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        address = try container.decode(String.self, forKey: .address)
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        blockingMode = try container.decodeIfPresent(SiteBlockingMode.self, forKey: .blockingMode) ?? .standard
        category = try container.decodeIfPresent(SiteCategory.self, forKey: .category) ?? .anime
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
        AnimeSite(name: "Animes Online CC", address: "https://animesonlinecc.to", isFavorite: true),
        AnimeSite(name: "AnimeFire", address: "https://animefire.one", isFavorite: true),
        AnimeSite(name: "Crunchyroll", address: "https://www.crunchyroll.com/pt-br"),
        AnimeSite(name: "Pluto TV Filmes", address: "https://pluto.tv/br/watch/live-tv/category/filmes-br/", category: .movie),
        AnimeSite(name: "Só Filmes Dublados", address: "https://www.youtube.com/@sofilmesdubladosptbr", category: .movie),
        AnimeSite(name: "Crunchyroll Filmes", address: "https://www.crunchyroll.com/pt-br", category: .movie)
    ]
}
