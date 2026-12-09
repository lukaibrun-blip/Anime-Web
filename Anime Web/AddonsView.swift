//
//  AddonsView.swift
//  Anime Web
//

import AVKit
import SwiftUI

// MARK: - Lista de addons

struct AddonsView: View {
    @ObservedObject var store: AddonStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                if store.installs.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label("Nenhum addon", systemImage: "puzzlepiece.extension")
                        } description: {
                            Text("Toque em + e cole o endereço do manifest.json de um addon.")
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    Section {
                        ForEach(store.installs) { install in
                            NavigationLink {
                                AddonCatalogsView(install: install)
                            } label: {
                                row(install)
                            }
                        }
                        .onDelete { store.remove(at: $0) }
                    } header: {
                        Text("Instalados")
                    } footer: {
                        Text("Fontes diretas (HTTP/HLS) tocam no player do app. Torrent, NZB e DRM não são suportados.")
                    }
                }
            }
            .navigationTitle("Addons")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Concluir") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddAddonSheet(store: store)
            }
        }
    }

    private func row(_ install: AddonInstall) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(install.manifest.name)
                .font(.body)
            if let description = install.manifest.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Text("v\(install.manifest.version) · \(install.url)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
    }
}

// MARK: - Adicionar

private struct AddAddonSheet: View {
    @ObservedObject var store: AddonStore
    @Environment(\.dismiss) private var dismiss

    @State private var address = ""
    @State private var isWorking = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Endereço do addon") {
                    TextField("https://…/manifest.json", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }

                if let message {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Text("O app lê o manifest.json do addon, os catálogos, os metadados e a lista de fontes. Só streams diretos (HTTP/HLS) tocam; torrent, NZB e conteúdo com DRM não são suportados.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Novo addon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await add() }
                    } label: {
                        if isWorking {
                            ProgressView()
                        } else {
                            Text("Adicionar").bold()
                        }
                    }
                    .disabled(isWorking || address.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func add() async {
        isWorking = true
        message = nil
        do {
            try await store.add(address)
            dismiss()
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isWorking = false
    }
}

// MARK: - Catálogos do addon

struct AddonCatalogsView: View {
    let install: AddonInstall

    var body: some View {
        List {
            if install.manifest.catalogs.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Sem catálogos",
                        systemImage: "square.grid.2x2",
                        description: Text("Este addon não publica catálogo; as fontes aparecem ao abrir um item pelo id.")
                    )
                    .listRowBackground(Color.clear)
                }
            } else {
                Section("Catálogos") {
                    ForEach(install.manifest.catalogs) { catalog in
                        NavigationLink {
                            AddonCatalogView(install: install, catalog: catalog)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(catalog.name)
                                Text(catalog.type)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(install.manifest.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Itens do catálogo

struct AddonCatalogView: View {
    let install: AddonInstall
    let catalog: AddonCatalog

    @State private var metas: [AddonMetaPreview] = []
    @State private var isLoading = false
    @State private var didLoad = false
    @State private var error: String?
    @State private var skip = 0

    private var endpoint: AddonEndpoint? {
        AddonEndpoint.make(from: install.url)
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 12)], spacing: 18) {
                ForEach(metas) { meta in
                    NavigationLink {
                        AddonMetaView(install: install, preview: meta)
                    } label: {
                        AddonPosterCard(meta: meta)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()

            if isLoading {
                ProgressView()
                    .padding()
            }

            if let error {
                VStack(spacing: 8) {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Tentar novamente") {
                        Task { await load(reset: true) }
                    }
                }
                .padding()
            } else if didLoad && metas.isEmpty && !isLoading {
                Text("Nada neste catálogo.")
                    .foregroundStyle(.secondary)
                    .padding()
            } else if !metas.isEmpty && !isLoading {
                Button("Carregar mais") {
                    Task { await load() }
                }
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(catalog.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !didLoad {
                await load(reset: true)
            }
        }
    }

    private func load(reset: Bool = false) async {
        guard let endpoint else {
            error = "Endereço do addon inválido."
            return
        }
        isLoading = true
        error = nil
        do {
            let page = try await AddonClient.catalog(endpoint, catalog: catalog, skip: reset ? 0 : skip)
            if reset {
                metas = page
            } else {
                metas.append(contentsOf: page)
            }
            didLoad = true
            skip = metas.count
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }
}

struct AddonPosterCard: View {
    let meta: AddonMetaPreview

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(uiColor: .secondarySystemFill))
                if let poster = meta.poster, let url = URL(string: poster) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .scaledToFill()
                    } placeholder: {
                        ProgressView()
                    }
                }
            }
            .frame(height: 152)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Text(meta.name)
                .font(.caption)
                .lineLimit(2)
                .foregroundStyle(Color(uiColor: .label))

            if let releaseInfo = meta.releaseInfo, !releaseInfo.isEmpty {
                Text(releaseInfo)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Detalhe e episódios

struct AddonMetaView: View {
    let install: AddonInstall
    let preview: AddonMetaPreview

    @State private var meta: AddonMeta?
    @State private var isLoading = false
    @State private var error: String?

    private var endpoint: AddonEndpoint? {
        AddonEndpoint.make(from: install.url)
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 14) {
                    if let poster = preview.poster, let url = URL(string: poster) {
                        AsyncImage(url: url) { image in
                            image
                                .resizable()
                                .scaledToFill()
                        } placeholder: {
                            Color(uiColor: .secondarySystemFill)
                        }
                        .frame(width: 92, height: 132)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(meta?.name ?? preview.name)
                            .font(.headline)
                        if let info = meta?.releaseInfo ?? preview.releaseInfo, !info.isEmpty {
                            Text(info)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if let description = meta?.description ?? preview.description, !description.isEmpty {
                            Text(description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(6)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            if let meta {
                if meta.videos.isEmpty {
                    Section {
                        NavigationLink {
                            AddonStreamsView(
                                install: install,
                                type: meta.type,
                                videoID: meta.id,
                                title: meta.name
                            )
                        } label: {
                            Label("Ver fontes", systemImage: "play.rectangle")
                        }
                    }
                } else {
                    ForEach(seasons(of: meta), id: \.self) { season in
                        Section(seasonTitle(season)) {
                            ForEach(videos(in: season, of: meta)) { video in
                                NavigationLink {
                                    AddonStreamsView(
                                        install: install,
                                        type: meta.type,
                                        videoID: video.id,
                                        title: videoLabel(video)
                                    )
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(videoLabel(video))
                                        if let overview = video.overview, !overview.isEmpty {
                                            Text(overview)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            } else if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let error {
                Section {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Tentar novamente") {
                        Task { await load() }
                    }
                }
            }
        }
        .navigationTitle(meta?.name ?? preview.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if meta == nil {
                await load()
            }
        }
    }

    private func load() async {
        guard let endpoint else {
            error = "Endereço do addon inválido."
            return
        }
        isLoading = true
        error = nil
        do {
            meta = try await AddonClient.meta(endpoint, type: preview.type, id: preview.id)
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }

    private func seasons(of meta: AddonMeta) -> [Int] {
        let values = meta.videos.map { $0.season ?? 0 }
        return Array(Set(values)).sorted()
    }

    private func videos(in season: Int, of meta: AddonMeta) -> [AddonVideo] {
        meta.videos
            .filter { ($0.season ?? 0) == season }
            .sorted { ($0.episode ?? 0) < ($1.episode ?? 0) }
    }

    private func seasonTitle(_ season: Int) -> String {
        season == 0 ? "Episódios" : "Temporada \(season)"
    }

    private func videoLabel(_ video: AddonVideo) -> String {
        let title = video.title ?? video.id
        if let episode = video.episode {
            return "E\(episode) — \(title)"
        }
        return title
    }
}

// MARK: - Fontes

struct AddonStreamsView: View {
    let install: AddonInstall
    let type: String
    let videoID: String
    let title: String

    @State private var streams: [AddonStream] = []
    @State private var isLoading = false
    @State private var didLoad = false
    @State private var error: String?
    @State private var playbackURL: URL?
    @State private var notice: String?

    private var endpoint: AddonEndpoint? {
        AddonEndpoint.make(from: install.url)
    }

    var body: some View {
        List {
            if isLoading {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Buscando fontes…")
                        .foregroundStyle(.secondary)
                }
            }

            if let error {
                Section {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Tentar novamente") {
                        Task { await load() }
                    }
                }
            }

            if !streams.isEmpty {
                Section {
                    ForEach(Array(streams.enumerated()), id: \.offset) { _, stream in
                        Button {
                            open(stream)
                        } label: {
                            row(stream)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Fontes encontradas")
                } footer: {
                    Text("Torrent não é suportado: o app só toca links diretos HTTP/HLS.")
                }
            } else if didLoad && error == nil && !isLoading {
                ContentUnavailableView(
                    "Nenhuma fonte",
                    systemImage: "antenna.radiowaves.left.and.right.slash",
                    description: Text("Este addon não devolveu fontes para este item.")
                )
                .listRowBackground(Color.clear)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !didLoad {
                await load()
            }
        }
        .fullScreenCover(item: $playbackURL) { url in
            ZStack(alignment: .topLeading) {
                AddonPlayerView(url: url)
                    .ignoresSafeArea()
                Button {
                    playbackURL = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .padding(12)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .padding(20)
            }
        }
        .alert("Não suportado", isPresented: Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )) {
            Button("OK", role: .cancel) { notice = nil }
        } message: {
            Text(notice ?? "")
        }
    }

    private func load() async {
        guard let endpoint else {
            error = "Endereço do addon inválido."
            return
        }
        isLoading = true
        error = nil
        do {
            streams = try await AddonClient.streams(endpoint, type: type, id: videoID)
            didLoad = true
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }

    private func open(_ stream: AddonStream) {
        if stream.isPlayableDirect, let text = stream.url, let url = URL(string: text) {
            playbackURL = url
            return
        }
        if let ytId = stream.ytId,
           let url = URL(string: "https://www.youtube.com/watch?v=\(ytId)") {
            UIApplication.shared.open(url)
            return
        }
        if let external = stream.externalUrl, let url = URL(string: external) {
            UIApplication.shared.open(url)
            return
        }
        if stream.infoHash != nil {
            notice = "Esta fonte é um torrent (infoHash). O app não transmite torrent; escolha uma fonte com link direto."
            return
        }
        notice = "Esta fonte não tem um link que o app consiga tocar."
    }

    private func row(_ stream: AddonStream) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon(for: stream))
                .foregroundStyle(Color.accentColor)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(stream.headline)
                    .font(.body)
                if let detail = stream.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer()
            if stream.isPlayableDirect {
                Image(systemName: "play.circle.fill")
                    .foregroundStyle(Color.accentColor)
            }
        }
        .contentShape(Rectangle())
    }

    private func icon(for stream: AddonStream) -> String {
        if stream.infoHash != nil { return "arrow.triangle.2.circlepath" }
        if stream.ytId != nil { return "play.rectangle" }
        if stream.externalUrl != nil { return "safari" }
        return "play.rectangle"
    }
}

// MARK: - Player

struct AddonPlayerView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        let player = AVPlayer(url: url)
        controller.player = player
        controller.allowsPictureInPicturePlayback = true
        controller.entersFullScreenWhenPlaybackBegins = true
        player.play()
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: ()) {
        uiViewController.player?.pause()
        uiViewController.player = nil
    }
}