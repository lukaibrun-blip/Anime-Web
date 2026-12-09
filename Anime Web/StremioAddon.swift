//
//  StremioAddon.swift
//  Anime Web
//

import Combine
import Foundation

// MARK: - Modelos do protocolo de addons

/// Addon instalado pelo usuário: a URL informada e o manifest já lido.
struct AddonInstall: Codable, Identifiable {
    let id: UUID
    let url: String
    let manifest: AddonManifest
}

struct AddonManifest: Codable, Identifiable {
    let id: String
    let version: String
    let name: String
    let description: String?
    let types: [String]
    let resources: [AddonResource]
    let catalogs: [AddonCatalog]
    let idPrefixes: [String]?
    let logo: String?

    private enum CodingKeys: String, CodingKey {
        case id, version, name, description, types, resources, catalogs, idPrefixes, logo
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        version = (try? container.decode(String.self, forKey: .version)) ?? "?"
        name = (try? container.decode(String.self, forKey: .name)) ?? "Addon"
        description = try? container.decodeIfPresent(String.self, forKey: .description)
        types = (try? container.decode([String].self, forKey: .types)) ?? []
        resources = (try? container.decode([AddonResource].self, forKey: .resources)) ?? []
        catalogs = (try? container.decode([AddonCatalog].self, forKey: .catalogs)) ?? []
        idPrefixes = try? container.decodeIfPresent([String].self, forKey: .idPrefixes)
        logo = try? container.decodeIfPresent(String.self, forKey: .logo)
    }

    /// O recurso pode estar declarado como texto ("stream") ou como objeto
    /// ({ "name": "stream", "types": [...] }).
    func supports(_ resource: String, type: String) -> Bool {
        resources.contains { item in
            guard item.name == resource else { return false }
            let allowedTypes = item.types ?? types
            if allowedTypes.isEmpty { return true }
            return allowedTypes.contains(type)
        }
    }
}

struct AddonResource: Codable {
    let name: String
    let types: [String]?
    let idPrefixes: [String]?

    private enum CodingKeys: String, CodingKey {
        case name, types, idPrefixes
    }

    init(from decoder: Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let name = try? single.decode(String.self) {
            self.name = name
            self.types = nil
            self.idPrefixes = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        types = try container.decodeIfPresent([String].self, forKey: .types)
        idPrefixes = try container.decodeIfPresent([String].self, forKey: .idPrefixes)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(types, forKey: .types)
        try container.encodeIfPresent(idPrefixes, forKey: .idPrefixes)
    }
}

struct AddonCatalog: Codable, Identifiable, Hashable {
    let type: String
    let id: String
    let name: String

    private enum CodingKeys: String, CodingKey {
        case type, id, name
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = (try? container.decode(String.self, forKey: .type)) ?? "movie"
        let catalogID = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        id = catalogID
        name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? catalogID
    }
}

struct AddonMetaPreview: Codable, Identifiable, Hashable {
    let id: String
    let type: String
    let name: String
    let poster: String?
    let posterShape: String?
    let releaseInfo: String?
    let description: String?

    private enum CodingKeys: String, CodingKey {
        case id, type, name, poster, posterShape, releaseInfo, description
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        type = (try? container.decode(String.self, forKey: .type)) ?? "movie"
        name = (try? container.decode(String.self, forKey: .name)) ?? "Sem título"
        poster = try? container.decodeIfPresent(String.self, forKey: .poster)
        posterShape = try? container.decodeIfPresent(String.self, forKey: .posterShape)
        releaseInfo = try? container.decodeIfPresent(String.self, forKey: .releaseInfo)
        description = try? container.decodeIfPresent(String.self, forKey: .description)
    }
}

struct AddonVideo: Codable, Identifiable, Hashable {
    let id: String
    let title: String?
    let season: Int?
    let episode: Int?
    let thumbnail: String?
    let released: String?
    let overview: String?

    private enum CodingKeys: String, CodingKey {
        case id, title, season, episode, thumbnail, released, overview
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        title = try? container.decodeIfPresent(String.self, forKey: .title)
        season = try? container.decodeIfPresent(Int.self, forKey: .season)
        episode = try? container.decodeIfPresent(Int.self, forKey: .episode)
        thumbnail = try? container.decodeIfPresent(String.self, forKey: .thumbnail)
        released = try? container.decodeIfPresent(String.self, forKey: .released)
        overview = try? container.decodeIfPresent(String.self, forKey: .overview)
    }
}

struct AddonMeta: Codable, Identifiable {
    let id: String
    let type: String
    let name: String
    let poster: String?
    let background: String?
    let description: String?
    let releaseInfo: String?
    let videos: [AddonVideo]

    private enum CodingKeys: String, CodingKey {
        case id, type, name, poster, background, description, releaseInfo, videos
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        type = (try? container.decode(String.self, forKey: .type)) ?? "movie"
        name = (try? container.decode(String.self, forKey: .name)) ?? "Sem título"
        poster = try? container.decodeIfPresent(String.self, forKey: .poster)
        background = try? container.decodeIfPresent(String.self, forKey: .background)
        description = try? container.decodeIfPresent(String.self, forKey: .description)
        releaseInfo = try? container.decodeIfPresent(String.self, forKey: .releaseInfo)
        videos = (try? container.decode([AddonVideo].self, forKey: .videos)) ?? []
    }
}

struct AddonStream: Codable {
    let name: String?
    let title: String?
    let description: String?
    let url: String?
    let ytId: String?
    let infoHash: String?
    let externalUrl: String?

    private enum CodingKeys: String, CodingKey {
        case name, title, description, url, ytId, infoHash, externalUrl
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try? container.decodeIfPresent(String.self, forKey: .name)
        title = try? container.decodeIfPresent(String.self, forKey: .title)
        description = try? container.decodeIfPresent(String.self, forKey: .description)
        url = try? container.decodeIfPresent(String.self, forKey: .url)
        ytId = try? container.decodeIfPresent(String.self, forKey: .ytId)
        infoHash = try? container.decodeIfPresent(String.self, forKey: .infoHash)
        externalUrl = try? container.decodeIfPresent(String.self, forKey: .externalUrl)
    }

    var headline: String {
        if let name, !name.isEmpty { return name }
        if let title, !title.isEmpty { return title }
        if let description, !description.isEmpty { return description }
        if infoHash != nil { return "Torrent" }
        return "Fonte"
    }

    var detail: String? {
        var parts: [String] = []
        if let title, !title.isEmpty, title != headline { parts.append(title) }
        if let description, !description.isEmpty, description != headline { parts.append(description) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var isPlayableDirect: Bool {
        guard let url, let scheme = URL(string: url)?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }
}

// MARK: - Respostas

struct AddonCatalogResponse: Decodable {
    let metas: [AddonMetaPreview]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        metas = (try? container.decode([AddonMetaPreview].self, forKey: .metas)) ?? []
    }

    private enum CodingKeys: String, CodingKey { case metas }
}

struct AddonMetaResponse: Decodable {
    let meta: AddonMeta

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let single = try? container.decode(AddonMeta.self, forKey: .meta) {
            meta = single
            return
        }
        let list = (try? container.decode([AddonMeta].self, forKey: .meta)) ?? []
        guard let first = list.first else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "meta vazio")
            )
        }
        meta = first
    }

    private enum CodingKeys: String, CodingKey { case meta }
}

struct AddonStreamsResponse: Decodable {
    let streams: [AddonStream]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        streams = (try? container.decode([AddonStream].self, forKey: .streams)) ?? []
    }

    private enum CodingKeys: String, CodingKey { case streams }
}

// MARK: - Endereço do addon

struct AddonEndpoint {
    let base: URL

    static func make(from input: String) -> AddonEndpoint? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            text = "https://" + text
        }
        guard var components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              components.host != nil else {
            return nil
        }
        var path = components.path
        if path.hasSuffix("/manifest.json") {
            path = String(path.dropLast("/manifest.json".count))
        }
        while path.hasSuffix("/") {
            path = String(path.dropLast())
        }
        components.path = path
        components.query = nil
        components.fragment = nil
        guard let base = components.url else { return nil }
        return AddonEndpoint(base: base)
    }

    var manifestURL: URL {
        URL(string: base.absoluteString + "/manifest.json") ?? base
    }

    func resourceURL(_ resource: String, type: String, id: String, extra: String? = nil) -> URL? {
        var text = base.absoluteString
        text += "/\(resource)/\(Self.segment(type))/\(Self.segment(id))"
        if let extra, !extra.isEmpty {
            text += "/" + extra
        }
        text += ".json"
        return URL(string: text)
    }

    /// Mantém ":" e os demais caracteres válidos de caminho, codificando o
    /// resto — IDs do Stremio costumam ser "tt123:1:2".
    private static func segment(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~:@!$&'()*+,;=")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

// MARK: - Cliente

enum AddonError: LocalizedError {
    case invalidURL
    case badStatus(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Endereço inválido. Use o link do manifest.json do addon."
        case .badStatus(let code):
            return "O addon respondeu com erro \(code)."
        case .empty:
            return "O addon não retornou nada."
        }
    }
}

enum AddonClient {
    static func loadManifest(from input: String) async throws -> AddonInstall {
        guard let endpoint = AddonEndpoint.make(from: input) else {
            throw AddonError.invalidURL
        }
        let manifest: AddonManifest = try await get(AddonManifest.self, from: endpoint.manifestURL)
        return AddonInstall(id: UUID(), url: endpoint.base.absoluteString, manifest: manifest)
    }

    static func catalog(
        _ endpoint: AddonEndpoint,
        catalog: AddonCatalog,
        skip: Int = 0
    ) async throws -> [AddonMetaPreview] {
        let extra = skip > 0 ? "skip=\(skip)" : nil
        guard let url = endpoint.resourceURL("catalog", type: catalog.type, id: catalog.id, extra: extra) else {
            throw AddonError.invalidURL
        }
        let response: AddonCatalogResponse = try await get(AddonCatalogResponse.self, from: url)
        return response.metas
    }

    static func meta(_ endpoint: AddonEndpoint, type: String, id: String) async throws -> AddonMeta {
        guard let url = endpoint.resourceURL("meta", type: type, id: id) else {
            throw AddonError.invalidURL
        }
        let response: AddonMetaResponse = try await get(AddonMetaResponse.self, from: url)
        return response.meta
    }

    static func streams(_ endpoint: AddonEndpoint, type: String, id: String) async throws -> [AddonStream] {
        guard let url = endpoint.resourceURL("stream", type: type, id: id) else {
            throw AddonError.invalidURL
        }
        let response: AddonStreamsResponse = try await get(AddonStreamsResponse.self, from: url)
        return response.streams
    }

    private static func get<T: Decodable>(_ type: T.Type, from url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("AnimeWeb/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw AddonError.badStatus(http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - Armazenamento

final class AddonStore: ObservableObject {
    @Published private(set) var installs: [AddonInstall]

    private static let storageKey = "AnimeWebAddons"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([AddonInstall].self, from: data) {
            installs = saved
        } else {
            installs = []
        }
    }

    func add(_ input: String) async throws {
        let install = try await AddonClient.loadManifest(from: input)
        DispatchQueue.main.async {
            guard !self.installs.contains(where: { $0.url == install.url }) else { return }
            self.installs.append(install)
            self.save()
        }
    }

    func remove(at offsets: IndexSet) {
        installs.remove(atOffsets: offsets)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(installs) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}