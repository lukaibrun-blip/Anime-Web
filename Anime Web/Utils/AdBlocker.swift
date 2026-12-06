//
//  AdBlocker.swift
//  Anime Web
//

import WebKit

/// Bloqueio local em melhor esforço: regras de conteúdo e uma barreira contra
/// pop-ups. Não modifica o conteúdo do site nem promete remoção total de
/// anúncios (players de terceiros podem continuar exibindo anúncios).
final class AdBlocker {
    static let shared = AdBlocker()

    /// Chamado quando uma solicitação é identificada como anúncio; usado apenas
    /// como estimativa de sessão, não como medição exata.
    var onRuleBlocked: (() -> Void)?

    private static let adDomains = [
        "adservice.google.com", "doubleclick.net", "googlesyndication.com",
        "googleadservices.com", "google-analytics.com", "googletagmanager.com",
        "googletagservices.com", "amazon-adsystem.com", "adnxs.com",
        "adsrvr.org", "adexchange.com", "criteo.com", "taboola.com",
        "outbrain.com", "popads.net", "popunders.me", "propellerads.com",
        "exoclick.com", "juicyads.com", "adsterra.com", "onclick.io",
        "adsco.re", "adfly.io", "popcash.net", "popmyads.com",
        "hilltopads.net", "adcash.com", "mgid.com", "adskeeper.com",
        "clickadu.com", "tsyndicate.com", "ad-maven.com", "poptm.com",
        "revcontent.com", "trafficjunky.com", "zedo.com", "adpushup.com",
        "profitableratecpm.com", "highperformanceformat.com", "pemsrv.com",
        "adnium.com", "trafficstars.com", "richads.com", "push.house",
        "adform.net", "smartadserver.com", "pubmatic.com", "openx.net",
        "rubiconproject.com", "casalemedia.com", "teads.tv", "adroll.com",
        "analytics.tiktok.com", "business-api.tiktok.com", "ads.tiktok.com"
    ]

    private static let selectors = [
        "#ad", "#ads", "#advert", "#advertisement", "#banner", "#popup",
        "#popunder", "#overlay-ad", "#ad-container", "#ad-wrapper",
        ".ad", ".ads", ".advert", ".advertisement", ".advertisement-banner",
        ".banner-ad", ".ad-container", ".ad-wrapper", ".adbox", ".adslot",
        ".google-ad", ".popup-overlay", ".sponsor-banner"
    ]

    /// Seletores aplicados em todos os sites: apenas camadas e blocos que são
    /// anúncio na prática. Servem para destravar a página quando um banner
    /// invisível fica por cima do player e come os toques.
    private static let overlaySelectors = [
        ".popup-overlay", "#popup", "#popunder", "#ad-overlay", ".ad-overlay",
        ".adsbygoogle", "#adsbygoogle", "ins.adsbygoogle", ".adsbygoogle-noablate",
        "#ad-container", ".ad-container", "#ad-wrapper", ".ad-wrapper",
        ".adbox", ".adslot", ".sponsor-banner", ".google-ad"
    ]

    private let rulesJSON: String = {
        let domainPatterns = AdBlocker.adDomains.map { NSRegularExpression.escapedPattern(for: $0) }
        let accessAllowlist = ["animesonlinecc.to", "youtube.com", "youtu.be", "dailymotion.com", "vimeo.com"]
        let escapedSelectors = AdBlocker.selectors.map { $0.replacingOccurrences(of: "\"", with: "\\\"") }
        let escapedOverlays = AdBlocker.overlaySelectors.map { $0.replacingOccurrences(of: "\"", with: "\\\"") }
        let domainGroup = "(\(domainPatterns.joined(separator: "|")))"
        return """
        [
          {
            "trigger": { "url-filter": "^https?://[^/]*\(domainGroup)(?:/|:|$)", "url-filter-is-case-sensitive": false },
            "action": { "type": "block" }
          },
          {
            "trigger": { "url-filter": "[-_/](300x250|336x280|728x90|300x600|320x50|468x60|160x600|970x250|320x100)[-_.]" },
            "action": { "type": "block" }
          },
          {
            "trigger": { "url-filter": ".*", "if-domain": \(jsonArray(accessAllowlist)) },
            "action": { "type": "css-display-none", "selector": "\(escapedSelectors.joined(separator: ", "))" }
          },
          {
            "trigger": { "url-filter": ".*" },
            "action": { "type": "css-display-none", "selector": "\(escapedOverlays.joined(separator: ", "))" }
          }
        ]
        """
    }()

    /// Bloqueia apenas anúncios claramente reconhecidos. Não intercepta
    /// window.open genérico: sites de vídeo usam esse mecanismo para abrir
    /// o player dos episódios em uma nova janela.
    private let popUpScriptSource = """
    (function () {
      document.addEventListener('click', function (event) {
        var target = event.target;
        if (!target || !target.closest) { return; }
        var link = target.closest('a[target="_blank"], a[target="blank"]');
        if (!link) { return; }
        try {
          var url = new URL(link.href, window.location.href);
          var host = url.hostname.toLowerCase();
          var path = url.pathname.toLowerCase();
          var adHost = host.indexOf('ads.') === 0 || host.indexOf('advert') !== -1 ||
                       host.indexOf('popunder') !== -1 || host.indexOf('popads') !== -1;
          var adPath = path.indexOf('/ads/') !== -1 || path.indexOf('/advert/') !== -1 ||
                       path.indexOf('/popunder/') !== -1;
          if (adHost || adPath) { event.preventDefault(); }
        } catch (error) {}
      }, true);
    })();
    """

    private var compiledRules: WKContentRuleList?

    /// Estado das regras locais para exibição na tela de ajustes.
    var rulesStatus: String {
        if compiledRules != nil {
            return "Regras locais ativas"
        }
        return "Regras locais sendo preparadas"
    }

    private init() {}

    func install(into configuration: WKWebViewConfiguration) {
        let script = WKUserScript(
            source: popUpScriptSource,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        configuration.userContentController.addUserScript(script)

        if let rules = compiledRules {
            configuration.userContentController.add(rules)
            return
        }

        compile { [weak configuration] rules in
            configuration?.userContentController.add(rules)
        }
    }

    /// Compila as regras no início do app. Instalar depois que o WKWebView já
    /// existe não afeta a página em carregamento, então a primeira página
    /// ficava sem bloqueio.
    func prepare() {
        guard compiledRules == nil else { return }
        compile { _ in }
    }

    private func compile(completion: @escaping (WKContentRuleList) -> Void) {
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "AnimeWebLocalAdRules",
            encodedContentRuleList: rulesJSON
        ) { [weak self] rules, _ in
            guard let rules else { return }
            DispatchQueue.main.async {
                self?.compiledRules = rules
                completion(rules)
            }
        }
    }

    /// Cancela redirecionamentos publicitários conhecidos; navegação legítima segue normalmente.
    func isAdRequest(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return Self.adDomains.contains(where: { host == $0 || host.hasSuffix(".\($0)") })
    }

    /// Janelas abertas pelos sites e redirecionamentos que são anúncio,
    /// aposta ou promoção. Os sites de anime usam pop-up para o player, então
    /// a barra aqui mira só o que é reconhecidamente indesejado — em melhor
    /// esforço, e sem tocar em navegação legítima.
    func isBlockedPopup(_ url: URL) -> Bool {
        if isAdRequest(url) { return true }
        guard let host = url.host?.lowercased(), !host.isEmpty else { return false }
        let labels = host.split(separator: ".").map(String.init)
        return labels.contains { label in
            Self.popupBlockMarkers.contains { label == $0 || label.hasPrefix($0) }
        }
    }

    func isAdRedirect(_ navigationAction: WKNavigationAction) -> Bool {
        guard let url = navigationAction.request.url else { return false }
        guard navigationAction.targetFrame == nil || navigationAction.targetFrame?.isMainFrame == true else {
            return false
        }
        if isAdRequest(url) { return true }
        let lower = url.absoluteString.lowercased()
        return Self.adPathMarkers.contains { lower.contains($0) }
    }

    private static let adPathMarkers = [
        "/ads/", "/advert", "/popunder", "/popup_ad", "=ad&", "&ad="
    ]

    /// Marcadores de host de páginas de anúncio/aposta/promoção, comparados por
    /// rótulo (ex.: "bet"-algo, "77mg"-algo) para evitar falso positivo em
    /// hospedeiros legítimos.
    private static let popupBlockMarkers = [
        "77mg", "bet", "apk", "promo", "bonus", "casino", "cassino",
        "poker", "slot", "bingo", "aposta", "brabet", "brgame",
        "esportiva", "blaze", "luck", "fortuna", "tiktok", "shopee", "shope"
    ]

    private static func jsonArray(_ values: [String]) -> String {
        let items = values.map { "\"\($0)\"" }.joined(separator: ", ")
        return "[\(items)]"
    }
}
