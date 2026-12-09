//
//  ContentView.swift
//  Anime Web
//

import SwiftUI
import WebKit

struct SessionSnapshot: Codable {
    let tabs: [SavedTab]
    let activeTabID: UUID?
}

enum UserAgentMode: String {
    case ios
    case desktop

    var title: String {
        switch self {
        case .ios: return "Padrão (iOS)"
        case .desktop: return "Desktop"
        }
    }

    var value: String? {
        switch self {
        case .ios: return nil
        case .desktop:
            return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
        }
    }
}

final class BrowserState: ObservableObject {
    static let defaultHomeURL = URL(string: "https://animesonlinecc.to")!
    private static let customHomeKey = "AnimeWebCustomHomeURL"
    private static let sitesKey = "AnimeWebSites"
    private static let sessionKey = "AnimeWebSession"
    private static let historyKey = "AnimeWebHistory"
    private static let migrationKey = "AnimeWebSitesMigration1"

    @Published var sites: [AnimeSite] = {
        var migrated = false
        var result: [AnimeSite] = AnimeSite.defaults
        if let data = UserDefaults.standard.data(forKey: BrowserState.sitesKey),
           let saved = try? JSONDecoder().decode([AnimeSite].self, from: data),
           !saved.isEmpty {
            result = saved
        }
        if !UserDefaults.standard.bool(forKey: BrowserState.migrationKey) {
            result = result.compactMap { site in
                if site.address.contains("betteranime") { return nil }
                if site.address.contains("animefire.plus") {
                    var updated = site
                    updated.address = "https://animefire.one"
                    return updated
                }
                return site
            }
            let known = Set(result.map(\.address))
            result += AnimeSite.defaults.filter { !known.contains($0.address) }
            migrated = true
        }
        if migrated {
            if let data = try? JSONEncoder().encode(result) {
                UserDefaults.standard.set(data, forKey: BrowserState.sitesKey)
            }
            UserDefaults.standard.set(true, forKey: BrowserState.migrationKey)
        }
        return result
    }() {
        didSet {
            if let data = try? JSONEncoder().encode(sites) {
                UserDefaults.standard.set(data, forKey: Self.sitesKey)
            }
        }
    }

    @Published var showingSitePicker = false

    @Published var customHomeURL: URL? = {
        guard let string = UserDefaults.standard.string(forKey: BrowserState.customHomeKey),
              let url = URL(string: string),
              let scheme = url.scheme, scheme == "https" || scheme == "http" else { return nil }
        return url
    }()

    @Published var tabs: [BrowserTab] = BrowserState.restoreTabs()
    @Published var activeTabID: UUID = BrowserState.restoreActiveTabID()
    @Published var shareItems: [URL]?
    @Published var showCopiedToast = false
    @Published var showingSettings = false
    @Published var showingTabs = false
    @Published var showingHistory = false
    @Published var showingAddons = false
    @Published var isSearchBarVisible = false
    @Published var searchText = ""
    @Published var history: [HistoryEntry] = {
        guard let data = UserDefaults.standard.data(forKey: BrowserState.historyKey),
              let saved = try? JSONDecoder().decode([HistoryEntry].self, from: data) else { return [] }
        // Descarta páginas de anúncio e aposta que tenham ficado registradas
        // antes desta regra.
        return saved.filter { !AdBlocker.shared.isBlockedPopup($0.url) }
    }()
    @Published var blockedCount = 0
    @Published var isJavaScriptEnabled = true
    @Published var isAdBlockingEnabled = true
    @Published var userAgentMode: UserAgentMode = .ios
    @Published var externalLink: URL?

    private var playbackPositions: [String: Double] = [:]
    private var lastPositionSave = Date.distantPast

    static let allowedHosts = [
        "animesonlinecc.to", "youtube.com", "youtu.be", "dailymotion.com", "vimeo.com"
    ]

    static func restoreTabs() -> [BrowserTab] {
        guard let data = UserDefaults.standard.data(forKey: sessionKey),
              let saved = try? JSONDecoder().decode(SessionSnapshot.self, from: data) else {
            return [BrowserTab()]
        }
        let restored = saved.tabs.compactMap { item -> BrowserTab? in
            guard let url = URL(string: item.url), url.host != nil else { return nil }
            // Abas de anúncio/aposta salvas antes da regra não voltam mais.
            if AdBlocker.shared.isBlockedPopup(url) { return nil }
            let tab = BrowserTab(homeURL: url)
            tab.currentURL = url
            tab.retryURL = url
            tab.customTitle = item.customTitle
            return tab
        }
        return restored.isEmpty ? [BrowserTab()] : restored
    }

    static func restoreActiveTabID() -> UUID {
        guard let data = UserDefaults.standard.data(forKey: sessionKey),
              let saved = try? JSONDecoder().decode(SessionSnapshot.self, from: data),
              let active = saved.activeTabID else { return UUID() }
        return active
    }

    func saveSession() {
        let savedTabs = tabs.map {
            SavedTab(id: $0.id, url: $0.currentURL.absoluteString, customTitle: $0.customTitle)
        }
        let snapshot = SessionSnapshot(tabs: savedTabs, activeTabID: activeTabID)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.sessionKey)
        }
    }

    func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Self.historyKey)
        }
    }

    var homeURL: URL {
        customHomeURL ?? Self.defaultHomeURL
    }

    var activeTab: BrowserTab {
        tabs.first { $0.id == activeTabID } ?? tabs[0]
    }

    func setHomeURL(_ url: URL) {
        customHomeURL = url
        UserDefaults.standard.set(url.absoluteString, forKey: Self.customHomeKey)
    }

    func isAllowedHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        if Self.allowedHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") }) {
            return true
        }
        return sites.contains { site in
            guard let siteHost = site.url?.host?.lowercased() else { return false }
            return host == siteHost || host.hasSuffix(".\(siteHost)")
        }
    }

    func addSite(name: String, address: String) {
        let site = AnimeSite(name: name, address: address)
        guard site.url != nil else { return }
        sites.append(site)
    }

    func removeSite(_ site: AnimeSite) {
        guard sites.count > 1 else { return }
        sites.removeAll { $0.id == site.id }
    }

    func resetSites() {
        sites = AnimeSite.defaults
    }

    func site(for url: URL) -> AnimeSite? {
        guard let host = url.host?.lowercased() else { return nil }
        return sites.first { site in
            guard let siteHost = site.url?.host?.lowercased() else { return false }
            return host == siteHost || host.hasSuffix(".\(siteHost)")
        }
    }

    func shouldBlockAds(in url: URL) -> Bool {
        guard isJavaScriptEnabled, isAdBlockingEnabled else { return false }
        return site(for: url)?.blockingMode != .off
    }

    func setCategory(_ category: SiteCategory, for site: AnimeSite) {
        guard let index = sites.firstIndex(where: { $0.id == site.id }) else { return }
        sites[index].category = category
    }

    func setBlockingMode(_ mode: SiteBlockingMode, for site: AnimeSite) {
        guard let index = sites.firstIndex(where: { $0.id == site.id }) else { return }
        sites[index].blockingMode = mode
        for tab in tabs where self.site(for: tab.currentURL)?.id == site.id {
            tab.webViewVersion += 1
        }
    }

    func toggleFavorite(_ site: AnimeSite) {
        guard let index = sites.firstIndex(where: { $0.id == site.id }) else { return }
        sites[index].isFavorite.toggle()
    }

    func moveSite(from source: IndexSet, to destination: Int) {
        sites.move(fromOffsets: source, toOffset: destination)
    }

    func removeSites(at offsets: IndexSet) {
        guard sites.count > offsets.count else { return }
        sites.remove(atOffsets: offsets)
    }

    func recordBlock() {
        blockedCount += 1
    }

    func recordHistory(url: URL, title: String, playbackPosition: Double = 0) {
        guard !AdBlocker.shared.isBlockedPopup(url) else { return }
        let host = url.host?.lowercased() ?? "site"
        let entry = HistoryEntry(
            url: url,
            title: title,
            siteHost: host,
            date: Date(),
            playbackPosition: playbackPosition
        )
        if let index = history.firstIndex(where: { $0.url == url }) {
            // Reabrir a mesma página não pode apagar o minuto já salvo.
            if playbackPosition > 0 {
                history[index] = entry
            } else {
                history[index] = HistoryEntry(
                    url: url,
                    title: title,
                    siteHost: host,
                    date: entry.date,
                    playbackPosition: history[index].playbackPosition
                )
            }
        } else {
            history.append(entry)
        }
        saveHistory()
    }

    func updatePlaybackPosition(_ seconds: Double, for url: URL) {
        playbackPositions[url.absoluteString] = seconds
        guard Date().timeIntervalSince(lastPositionSave) >= 10 else { return }
        lastPositionSave = Date()
        mergePlaybackPositions()
    }

    /// Grava no histórico a posição mais recente recebida do player. O player
    /// avisa a cada poucos segundos, então a escrita em disco é agrupada.
    func flushPlaybackPositions() {
        lastPositionSave = Date()
        mergePlaybackPositions()
    }

    private func mergePlaybackPositions() {
        guard !playbackPositions.isEmpty else { return }
        var changed = false
        for index in history.indices {
            guard let seconds = playbackPositions[history[index].url.absoluteString] else { continue }
            if abs(history[index].playbackPosition - seconds) >= 1 {
                history[index].playbackPosition = seconds
                changed = true
            }
        }
        playbackPositions.removeAll()
        if changed {
            saveHistory()
        }
    }

    func clearHistory() {
        history.removeAll()
        saveHistory()
    }

    func clearHistory(for siteHost: String) {
        history.removeAll { $0.siteHost == siteHost }
        saveHistory()
    }

    func openHistoryEntry(_ entry: HistoryEntry) {
        let tab = activeTab
        if let host = tab.currentURL.host?.lowercased(), host != entry.siteHost {
            tab.resetWebView()
        }
        tab.currentURL = entry.url
        tab.retryURL = entry.url
        tab.pendingPlaybackPosition = playbackPositions[entry.url.absoluteString] ?? entry.playbackPosition
        tab.webView?.load(URLRequest(url: entry.url))
        showingHistory = false
    }

    private var toastTask: Task<Void, Never>?

    func rebuildWebView() {
        for tab in tabs {
            tab.webViewVersion += 1
        }
    }

    func showTab(_ tab: BrowserTab) {
        if activeTabID != tab.id {
            let outgoing = activeTab
            PictureInPictureController.request(in: outgoing.webView)
            outgoing.isPlaying = false
        }
        activeTabID = tab.id
        saveSession()
    }

    func newTab(with url: URL? = nil, requestPictureInPicture: Bool = true) {
        let outgoing = activeTab
        if requestPictureInPicture {
            PictureInPictureController.request(in: outgoing.webView)
        }
        let tab = BrowserTab(homeURL: homeURL)
        if let url {
            tab.retryURL = url
            tab.currentURL = url
        }
        tabs.append(tab)
        activeTabID = tab.id
        showingTabs = false
        saveSession()
    }

    /// Janela aberta pelo próprio site (na prática, o player do episódio)
    /// vira uma aba do app. Janelas de outros endereços são fechadas antes de
    /// chegar aqui.
    func openPopupTab(with url: URL) {
        if let existing = tabs.first(where: { $0.currentURL == url || $0.retryURL == url }) {
            activeTabID = existing.id
            saveSession()
            return
        }
        guard tabs.count < 12 else {
            recordBlock()
            return
        }
        newTab(with: url, requestPictureInPicture: false)
    }

    func duplicateTab(_ source: BrowserTab) {
        let tab = BrowserTab(homeURL: homeURL)
        tab.retryURL = source.currentURL
        tab.currentURL = source.currentURL
        tab.customTitle = source.customTitle
        tabs.append(tab)
        activeTabID = tab.id
        showingTabs = false
        saveSession()
    }

    func closeTab(_ tab: BrowserTab) {
        guard tabs.count > 1 else { return }
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.remove(at: index)
        if activeTabID == tab.id {
            activeTabID = tabs[min(index, tabs.count - 1)].id
        }
        saveSession()
    }

    func closeOtherTabs() {
        tabs = tabs.filter { $0.id == activeTabID }
        saveSession()
    }

    func moveTab(from source: IndexSet, to destination: Int) {
        tabs.move(fromOffsets: source, toOffset: destination)
        saveSession()
    }

    func clearSiteData() {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.fetchDataRecords(ofTypes: types) { records in
            dataStore.removeData(
                ofTypes: types,
                for: records
            ) { }
        }
    }

    func copyCurrentLink() {
        UIPasteboard.general.string = activeTab.currentURL.absoluteString
        showCopiedToast = true
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            showCopiedToast = false
        }
    }

    func goBack() {
        activeTab.webView?.goBack()
    }

    func goForward() {
        activeTab.webView?.goForward()
    }

    func reload() {
        activeTab.webView?.reload()
    }

    func goHome() {
        activeTab.retryURL = homeURL
        activeTab.webView?.load(URLRequest(url: homeURL))
    }

    func retry() {
        let tab = activeTab
        tab.loadError = nil
        tab.isLoading = true
        tab.estimatedProgress = 0
        tab.webView?.load(URLRequest(url: tab.retryURL))
    }

    func scrollToTop() {
        let scrollView = activeTab.webView?.scrollView
        scrollView?.setContentOffset(CGPoint(x: scrollView?.contentOffset.x ?? 0, y: 0), animated: true)
    }

    func find(_ text: String) {
        guard let interaction = activeTab.webView?.findInteraction else { return }
        if !text.isEmpty {
            interaction.searchText = text
        }
        interaction.presentFindNavigator(showingReplace: false)
    }

    func closeSearch() {
        isSearchBarVisible = false
        searchText = ""
        activeTab.webView?.findInteraction?.dismissFindNavigator()
    }
}

struct ContentView: View {
    @StateObject private var state = BrowserState()
    @StateObject private var connectivity = ConnectivityMonitor()
    @StateObject private var addons = AddonStore()
    @ScaledMetric(relativeTo: .body) private var buttonSize: CGFloat = 36
    @State private var idleTimerDisabled = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            progressBar

            if state.isSearchBarVisible {
                searchBar
            }

            ZStack {
                WebView(tab: state.activeTab, browserState: state)
                    .id("\(state.activeTab.id.uuidString)-\(state.activeTab.webViewVersion)")

                if let error = state.activeTab.loadError {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 36))
                            .foregroundStyle(.secondary)
                        Text("Não foi possível carregar o site.")
                            .font(.headline)
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Tentar novamente") {
                            state.retry()
                        }
                        .buttonStyle(.borderedProminent)
                        .padding(.top, 4)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemBackground))
                    .contentShape(Rectangle())
                } else if state.activeTab.isLoading && !state.activeTab.hasLoadedOnce {
                    VStack(spacing: 16) {
                        ProgressView()
                            .controlSize(.large)
                        Text("Carregando o site…")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemBackground))
                    .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .leading) {
                if state.activeTab.canGoBack {
                    Rectangle()
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 3)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .trailing) {
                if state.activeTab.canGoForward {
                    Rectangle()
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 3)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                NavigationEdgeGestures(
                    canGoBack: state.activeTab.canGoBack,
                    canGoForward: state.activeTab.canGoForward,
                    goBack: { state.goBack() },
                    goForward: { state.goForward() }
                )
            }
            .overlay(alignment: .bottomTrailing) {
                if state.activeTab.isScrolled {
                    Button {
                        state.scrollToTop()
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(Color(uiColor: .label))
                            .frame(width: 40, height: 40)
                            .background(.regularMaterial, in: Circle())
                            .shadow(radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                    .padding(.bottom, 28)
                    .accessibilityLabel("Voltar ao topo")
                    .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                if state.showCopiedToast {
                    Text("Link copiado")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 32)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: state.showCopiedToast)
        }
        .background(Color(uiColor: .systemBackground))
        .sheet(item: $state.externalLink) { url in
            ExternalLinkSheet(url: url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                state.externalLink = nil
            } onCancel: {
                state.externalLink = nil
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $state.showingTabs) {
            TabsSheet(state: state)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $state.showingSitePicker) {
            SitePickerSheet(state: state)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $state.showingHistory) {
            HistorySheet(state: state)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $state.showingAddons) {
            AddonsView(store: addons)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                state.flushPlaybackPositions()
                state.saveSession()
                state.saveHistory()
                PictureInPictureController.request(in: state.activeTab.webView)
            }
            updateIdleTimer()
        }
        .onChange(of: state.activeTabID) { _, _ in
            updateIdleTimer()
        }
        .onReceive(NotificationCenter.default.publisher(for: .playbackStateChanged)) { _ in
            updateIdleTimer()
        }
        .onAppear {
            connectivity.onReconnected = { [weak state] in
                state?.reload()
            }
        }
        .onDisappear {
            idleTimerDisabled = false
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private func updateIdleTimer() {
        // `isIdleTimerDisabled` é reatribuído apenas quando o estado muda: a
        // atribuição repetida tinha custo alto na thread principal.
        let shouldDisable = state.activeTab.isPlaying
        guard shouldDisable != idleTimerDisabled else { return }
        idleTimerDisabled = shouldDisable
        UIApplication.shared.isIdleTimerDisabled = shouldDisable
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Buscar na página", text: $state.searchText)
                .textFieldStyle(.plain)
                .onSubmit {
                    state.find(state.searchText)
                }
            Button {
                state.find(state.searchText)
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Próximo")
            Button {
                state.closeSearch()
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fechar busca")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.regularMaterial)
    }

    private var toolbar: some View {
        HStack(spacing: 6) {
            circleButton(
                systemImage: "chevron.left",
                label: "Voltar",
                isEnabled: state.activeTab.canGoBack
            ) {
                state.goBack()
            }
            .keyboardShortcut(.leftArrow, modifiers: .command)

            Button {
                state.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Color(uiColor: .label))
                    .frame(width: buttonSize, height: buttonSize)
                    .background(Color(uiColor: .secondarySystemFill))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Recarregar")
            .keyboardShortcut("r", modifiers: .command)

            Button {
                state.goForward()
            } label: {
                EmptyView()
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
            .keyboardShortcut(.rightArrow, modifiers: .command)

            Text("Anime Web")
                .font(.headline)
                .frame(maxWidth: .infinity)

            circleButton(systemImage: "house", label: "Início") {
                state.goHome()
            }

            Menu {
                Label(
                    connectivity.isOnline ? "Online" : "Sem conexão",
                    systemImage: connectivity.isOnline ? "wifi" : "wifi.slash"
                )
                .foregroundStyle(connectivity.isOnline ? .primary : .secondary)

                Toggle("Recarregar ao reconectar", isOn: $connectivity.reloadOnReconnect)

                Text("Anúncios bloqueados (estimativa): \(state.blockedCount) nesta sessão")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Bloqueio em melhor esforço; players de terceiros podem exibir anúncios.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Button {
                    UIApplication.shared.open(state.activeTab.currentURL, options: [:], completionHandler: nil)
                } label: {
                    Label("Abrir no Safari", systemImage: "safari")
                }

                Button {
                    state.shareItems = [state.activeTab.currentURL]
                } label: {
                    Label("Compartilhar", systemImage: "square.and.arrow.up")
                }

                Button {
                    state.isSearchBarVisible = true
                } label: {
                    Label("Buscar na página", systemImage: "magnifyingglass")
                }

                Button {
                    state.copyCurrentLink()
                } label: {
                    Label("Copiar link", systemImage: "doc.on.doc")
                }

                Button {
                    state.showingSettings = true
                } label: {
                    Label("Ajustes", systemImage: "slider.horizontal.3")
                }

                Menu {
                    ForEach([UserAgentMode.ios, .desktop], id: \.self) { mode in
                        Button {
                            state.userAgentMode = mode
                            state.rebuildWebView()
                        } label: {
                            Label(mode.title, systemImage: state.userAgentMode == mode ? "checkmark" : "")
                        }
                    }
                } label: {
                    Label("Agente de usuário", systemImage: "desktopcomputer")
                }

                Button {
                    state.showingTabs = true
                } label: {
                    Label("Abas (\(state.tabs.count))", systemImage: "square.on.square")
                }

                Button {
                    state.showingHistory = true
                } label: {
                    Label("Histórico", systemImage: "clock.arrow.circlepath")
                }

                Button {
                    state.showingAddons = true
                } label: {
                    Label("Addons", systemImage: "puzzlepiece.extension")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 21, weight: .regular))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: buttonSize, height: buttonSize)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mais")
            .sheet(isPresented: Binding(
                get: { state.shareItems != nil },
                set: { if !$0 { state.shareItems = nil } }
            )) {
                ShareSheet(items: state.shareItems ?? [])
            }
            .sheet(isPresented: $state.showingSettings) {
                SettingsView(state: state)
            }
        }
        .padding(.horizontal, isRegularWidth ? 24 : 8)
        .padding(.vertical, isRegularWidth ? 12 : 8)
        .background(.regularMaterial, in: Capsule())
        .padding(.horizontal, isRegularWidth ? 24 : 16)
        .padding(.vertical, 8)
    }

    private func circleButton(
        systemImage: String,
        label: String,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(Color(uiColor: .label))
                .frame(width: buttonSize, height: buttonSize)
                .background(Color(uiColor: .secondarySystemFill))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }

    private var progressBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Color(uiColor: .secondarySystemFill)
                Color.accentColor
                    .frame(width: geometry.size.width * state.activeTab.estimatedProgress)
            }
        }
        .frame(height: 2)
        .padding(.horizontal, isRegularWidth ? 24 : 16)
        .opacity(state.activeTab.isLoading ? 1 : 0)
    }
}

private struct NavigationEdgeGestures: View {
    let canGoBack: Bool
    let canGoForward: Bool
    let goBack: () -> Void
    let goForward: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let edgeWidth = min(24, geometry.size.width * 0.08)
            HStack(spacing: 0) {
                if canGoBack {
                    Color.clear
                        .frame(width: edgeWidth)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 24)
                                .onEnded { value in
                                    if value.translation.width > 60,
                                       abs(value.translation.width) > abs(value.translation.height) {
                                        goBack()
                                    }
                                }
                        )
                }

                Color.clear.frame(maxWidth: .infinity)

                if canGoForward {
                    Color.clear
                        .frame(width: edgeWidth)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 24)
                                .onEnded { value in
                                    if value.translation.width < -60,
                                       abs(value.translation.width) > abs(value.translation.height) {
                                        goForward()
                                    }
                                }
                        )
                }
            }
        }
        .allowsHitTesting(canGoBack || canGoForward)
    }
}

private struct SitePickerSheet: View {
    @ObservedObject var state: BrowserState
    @Environment(\.dismiss) private var dismiss
    @State private var category: SiteCategory = .anime

    private var sortedSites: [AnimeSite] {
        state.sites.filter { $0.category == category }.sorted { first, second in
            if first.isFavorite != second.isFavorite { return first.isFavorite }
            return false
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Categoria", selection: $category) {
                        Text("Animes").tag(SiteCategory.anime)
                        Text("Filmes").tag(SiteCategory.movie)
                    }
                    .pickerStyle(.segmented)
                }
                Section(category == .anime ? "Escolha um site de anime" : "Escolha um site de filmes") {
                    ForEach(sortedSites) { site in
                        Button {
                            if let url = site.url {
                                state.newTab(with: url)
                            }
                            dismiss()
                        } label: {
                            HStack {
                                if site.isFavorite {
                                    Image(systemName: "star.fill")
                                        .foregroundStyle(.yellow)
                                } else {
                                    Image(systemName: "safari")
                                        .foregroundStyle(Color.accentColor)
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(site.name)
                                        .font(.body)
                                    Text(site.address)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "plus")
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Novo site")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        state.showingSettings = true
                        dismiss()
                    } label: {
                        Label("Editar sites", systemImage: "gearshape")
                    }
                }
            }
        }
    }
}

private struct TabsSheet: View {
    @ObservedObject var state: BrowserState
    @Environment(\.dismiss) private var dismiss
    @State private var renamingTab: BrowserTab?
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(state.tabs) { tab in
                    Button {
                        state.showTab(tab)
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "square.on.square")
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(tab.customTitle.isEmpty ? (tab.currentURL.host ?? "Anime Web") : tab.customTitle)
                                    .font(.body)
                                Text(tab.currentURL.absoluteString)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button {
                                renamingTab = tab
                                newName = tab.customTitle
                            } label: {
                                Image(systemName: "pencil")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            if tab.id == state.activeTabID {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button("Fechar", role: .destructive) {
                            state.closeTab(tab)
                        }
                        Button("Renomear") {
                            renamingTab = tab
                            newName = tab.customTitle
                        }
                        .tint(Color.accentColor)
                        Button("Duplicar") {
                            state.duplicateTab(tab)
                        }
                        .tint(Color.accentColor)
                    }
                }
                .onMove { source, destination in
                    state.moveTab(from: source, to: destination)
                }
            }
            .alert("Renomear aba", isPresented: Binding(
                get: { renamingTab != nil },
                set: { if !$0 { renamingTab = nil } }
            )) {
                TextField("Nome da aba", text: $newName)
                Button("Cancelar", role: .cancel) {
                    renamingTab = nil
                }
                Button("Salvar") {
                    renamingTab?.customTitle = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                    renamingTab = nil
                }
            }
            .navigationTitle("Abas")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Concluir") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            dismiss()
                            state.showingSitePicker = true
                        } label: {
                            Label("Nova aba", systemImage: "plus")
                        }

                        Button("Fechar outras", role: .destructive) {
                            state.closeOtherTabs()
                        }
                        .disabled(state.tabs.count <= 1)
                    } label: {
                        Label("Mais abas", systemImage: "square.on.square")
                    }
                }
            }
        }
    }
}

private struct HistorySheet: View {
    @ObservedObject var state: BrowserState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSite = "Todos"

    private var sites: [String] {
        ["Todos"] + Array(Set(state.history.map(\.siteHost))).sorted()
    }

    private var entries: [HistoryEntry] {
        let filtered = selectedSite == "Todos"
            ? state.history
            : state.history.filter { $0.siteHost == selectedSite }
        return filtered.reversed()
    }

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView(
                        "Nenhuma página visitada",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("As páginas abertas nesta sessão aparecerão aqui.")
                    )
                } else {
                    List {
                        Section {
                            Picker("Site", selection: $selectedSite) {
                                ForEach(sites, id: \.self) { site in
                                    Text(site == "Todos" ? "Todos os sites" : site)
                                        .tag(site)
                                }
                            }
                        }
                        ForEach(entries) { entry in
                            Button {
                                state.openHistoryEntry(entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(entry.title)
                                        .font(.body)
                                    Text(entry.url.absoluteString)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                    if entry.playbackPosition > 0 {
                                        Text("Vídeo em \(Int(entry.playbackPosition / 60)) min")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing) {
                                Button {
                                    state.setHomeURL(entry.url)
                                } label: {
                                    Label("Definir como início", systemImage: "house")
                                }
                                .tint(Color.accentColor)

                                Button(role: .destructive) {
                                    state.history.removeAll { $0.id == entry.id }
                                } label: {
                                    Label("Apagar", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Histórico")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Concluir") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Apagar histórico", role: .destructive) {
                        if selectedSite == "Todos" {
                            state.clearHistory()
                        } else {
                            state.clearHistory(for: selectedSite)
                        }
                    }
                }
            }
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

private struct ExternalLinkSheet: View {
    let url: URL
    let onOpen: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "safari")
                .font(.system(size: 36))
                .foregroundStyle(Color.accentColor)

            Text("Abrir link externo?")
                .font(.headline)

            Text(url.absoluteString)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)

            HStack(spacing: 12) {
                Button("Cancelar", role: .cancel, action: onCancel)
                    .buttonStyle(.bordered)

                Button("Abrir no Safari", action: onOpen)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    ContentView()
}
