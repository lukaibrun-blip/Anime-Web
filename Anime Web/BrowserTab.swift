//
//  BrowserTab.swift
//  Anime Web
//

import Combine
import Foundation
import SwiftUI
import WebKit

extension Notification.Name {
    static let playbackStateChanged = Notification.Name("playbackStateChanged")
}

struct SavedTab: Codable {
    let id: UUID
    let url: String
    let customTitle: String
}

final class BrowserTab: ObservableObject, Identifiable {
    let id = UUID()
    let homeURL: URL

    init(homeURL: URL = BrowserState.defaultHomeURL) {
        self.homeURL = homeURL
        self.currentURL = homeURL
        self.retryURL = homeURL
    }

    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var estimatedProgress = 0.0
    @Published var isLoading = true
    @Published var currentURL = BrowserState.defaultHomeURL
    @Published var hasLoadedOnce = false
    @Published var loadError: String?
    @Published var retryURL = BrowserState.defaultHomeURL
    @Published var isPlaying = false
    @Published var isScrolled = false
    @Published var webViewVersion = 0
    @Published var customTitle = ""
    var pendingPlaybackPosition: Double = 0

    func resetWebView() {
        webViewVersion += 1
        pendingPlaybackPosition = 0
    }

    var webView: WKWebView?
}

private let zoomScript = WKUserScript(
    source: """
    (function () {
      var meta = document.querySelector('meta[name="viewport"]');
      if (!meta) {
        meta = document.createElement('meta');
        meta.name = 'viewport';
        document.documentElement.appendChild(meta);
      }
      var content = meta.getAttribute('content') || '';
      if (content.indexOf('user-scalable=no') !== -1) {
        content = content.replace(/user-scalable\\s*=\\s*no/, 'user-scalable=yes');
      }
      if (content.indexOf('maximum-scale') === -1) {
        content += (content.length ? ',' : '') + 'maximum-scale=5';
      }
      meta.setAttribute('content', content);
    })();
    """,
    injectionTime: .atDocumentStart,
    forMainFrameOnly: true
)

private let playbackStatusScript = WKUserScript(
    source: """
    (function () {
      function notify() {
        var playing = false;
        var videos = document.querySelectorAll('video');
        for (var i = 0; i < videos.length; i++) {
          var video = videos[i];
          if (!video.paused && !video.ended && video.readyState > 2) {
            playing = true;
            break;
          }
        }
        try {
          window.webkit.messageHandlers.animeWebPlayback.postMessage(playing ? 'playing' : 'stopped');
        } catch (error) {}
      }
      document.addEventListener('play', notify, true);
      document.addEventListener('pause', notify, true);
      document.addEventListener('ended', notify, true);
      document.addEventListener('timeupdate', notify, true);
      window.addEventListener('pagehide', function () {
        try { window.webkit.messageHandlers.animeWebPlayback.postMessage('stopped'); } catch (error) {}
      }, false);
      document.addEventListener('DOMContentLoaded', notify, false);
    })();
    """,
    injectionTime: .atDocumentStart,
    forMainFrameOnly: false
)

private let playbackPositionScript = WKUserScript(
    source: """
    (function () {
      function current() {
        var videos = document.querySelectorAll('video');
        for (var i = 0; i < videos.length; i++) {
          if (!videos[i].paused && !videos[i].ended) { return videos[i]; }
        }
        return videos.length ? videos[0] : null;
      }
      function report() {
        var video = current();
        if (video && video.duration > 0 && isFinite(video.currentTime)) {
          try {
            window.webkit.messageHandlers.animeWebPosition.postMessage({
              time: video.currentTime, href: window.location.href
            });
          } catch (error) {}
        }
      }
      document.addEventListener('timeupdate', report, true);
      document.addEventListener('pause', report, true);
      window.addEventListener('pagehide', report, false);
      document.addEventListener('DOMContentLoaded', function () {
        try {
          var raw = sessionStorage.getItem('__animeWebPosition');
          if (!raw) { return; }
          var saved = JSON.parse(raw);
          var video = document.querySelector('video');
          if (!video || !saved || saved.href !== window.location.href) { return; }
          var restore = function () {
            if (video.readyState > 0 && isFinite(saved.time)) {
              video.currentTime = Math.min(saved.time, video.duration || saved.time);
            }
          };
          if (video.readyState > 0) { restore(); }
          else { video.addEventListener('loadedmetadata', restore, { once: true }); }
        } catch (error) {}
      }, false);
    })();
    """,
    injectionTime: .atDocumentStart,
    forMainFrameOnly: false
)

private let pictureInPictureScript = WKUserScript(
    source: """
    (function () {
      function enterPiP() {
        var videos = document.querySelectorAll('video');
        for (var i = 0; i < videos.length; i++) {
          var video = videos[i];
          if (video.paused || video.ended) { continue; }
          if (document.pictureInPictureElement === video) { return; }
          try {
            if (typeof video.requestPictureInPicture === 'function') {
              var request = video.requestPictureInPicture();
              if (request && typeof request.catch === 'function') {
                request.catch(function () {});
              }
              return;
            }
            if (typeof video.webkitSetPresentationMode === 'function') {
              video.webkitSetPresentationMode('picture-in-picture');
              return;
            }
          } catch (error) {}
        }
      }
      window.addEventListener('message', function (event) {
        if (event.data === '__animeWebEnterPiP') { enterPiP(); }
      }, false);
      window.__animeWebEnterPiP = function () {
        enterPiP();
        var frames = document.querySelectorAll('iframe');
        for (var i = 0; i < frames.length; i++) {
          try { frames[i].contentWindow.postMessage('__animeWebEnterPiP', '*'); } catch (error) {}
        }
      };
    })();
    """,
    injectionTime: .atDocumentStart,
    forMainFrameOnly: false
)

struct WebView: UIViewRepresentable {
    @ObservedObject var tab: BrowserTab
    let browserState: BrowserState

    func makeCoordinator() -> Coordinator {
        Coordinator(tab: tab, browserState: browserState)
    }

    func makeUIView(context: Context) -> WKWebView {
        makeWebView(context: context)
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.version != tab.webViewVersion else { return }
        context.coordinator.invalidate()
        webView.removeFromSuperview()
        let replacement = makeWebView(context: context)
        replacement.frame = webView.frame
        webView.superview?.insertSubview(replacement, aboveSubview: webView)
    }

    private func makeWebView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = browserState.isJavaScriptEnabled
        if browserState.shouldBlockAds(in: tab.retryURL) {
            AdBlocker.shared.install(into: configuration)
        }
        let contentController = configuration.userContentController
        contentController.addUserScript(zoomScript)
        contentController.addUserScript(playbackStatusScript)
        contentController.add(context.coordinator, name: "animeWebPlayback")
        contentController.add(context.coordinator, name: "animeWebPosition")
        contentController.addUserScript(playbackPositionScript)
        contentController.addUserScript(pictureInPictureScript)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = browserState.userAgentMode.value ?? webView.customUserAgent
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isFindInteractionEnabled = true

        tab.webView = webView
        context.coordinator.observe(webView)

        tab.isLoading = true
        tab.estimatedProgress = 0
        let position = tab.pendingPlaybackPosition
        if position > 0 {
            let script = """
            (function () {
              try {
                sessionStorage.setItem('__animeWebPosition', JSON.stringify({
                  time: \(position), href: '\(tab.retryURL.absoluteString)'
                }));
              } catch (error) {}
            })();
            """
            webView.evaluateJavaScript(script) { _, _ in }
        }
        webView.load(URLRequest(url: tab.retryURL))

        return webView
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let tab: BrowserTab
        private let browserState: BrowserState
        var version: Int
        private weak var observedWebView: WKWebView?
        private var progressObservation: NSKeyValueObservation?
        private var loadingObservation: NSKeyValueObservation?
        private var urlObservation: NSKeyValueObservation?
        private var scrollObservation: NSKeyValueObservation?

        init(tab: BrowserTab, browserState: BrowserState) {
            self.tab = tab
            self.browserState = browserState
            self.version = tab.webViewVersion
            super.init()
        }

        func invalidate() {
            observedWebView?.configuration.userContentController.removeScriptMessageHandler(
                forName: "animeWebPlayback"
            )
            observedWebView?.configuration.userContentController.removeScriptMessageHandler(
                forName: "animeWebPosition"
            )
            observedWebView = nil
            tab.isPlaying = false
            progressObservation = nil
            loadingObservation = nil
            urlObservation = nil
            scrollObservation = nil
            tab.isScrolled = false
            version = tab.webViewVersion
        }

        func observe(_ webView: WKWebView) {
            observedWebView = webView
            progressObservation = webView.observe(\.estimatedProgress) { [weak self] webView, _ in
                let progress = webView.estimatedProgress
                DispatchQueue.main.async { self?.tab.estimatedProgress = progress }
            }
            loadingObservation = webView.observe(\.isLoading) { [weak self] webView, _ in
                let loading = webView.isLoading
                DispatchQueue.main.async { self?.tab.isLoading = loading }
            }
            urlObservation = webView.observe(\.url) { [weak self] webView, _ in
                guard let url = webView.url else { return }
                DispatchQueue.main.async { self?.tab.currentURL = url }
            }
            scrollObservation = webView.scrollView.observe(\.contentOffset, options: .initial) { [weak self] scrollView, _ in
                let scrolled = scrollView.contentOffset.y > 160
                DispatchQueue.main.async { self?.tab.isScrolled = scrolled }
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            if message.name == "animeWebPosition" {
                guard let body = message.body as? [String: Any],
                      let time = body["time"] as? Double,
                      let href = body["href"] as? String,
                      let url = URL(string: href) else { return }
                DispatchQueue.main.async {
                    self.browserState.updatePlaybackPosition(time, for: url)
                }
                return
            }
            guard message.name == "animeWebPlayback" else { return }
            let playing = message.body as? String == "playing"
            DispatchQueue.main.async {
                self.tab.isPlaying = playing
                NotificationCenter.default.post(name: .playbackStateChanged, object: nil)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            let blockingEnabled = browserState.shouldBlockAds(in: tab.currentURL)
            if navigationAction.navigationType == .other,
               blockingEnabled,
               let url = navigationAction.request.url,
               navigationAction.targetFrame?.isMainFrame == false,
               AdBlocker.shared.isAdRequest(url) {
                browserState.recordBlock()
                decisionHandler(.cancel)
                return
            }

            if blockingEnabled && AdBlocker.shared.isAdRedirect(navigationAction) {
                browserState.recordBlock()
                decisionHandler(.cancel)
                return
            }

            guard navigationAction.targetFrame?.isMainFrame == true,
                  let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if let scheme = url.scheme, scheme != "http" && scheme != "https" {
                browserState.externalLink = url
                decisionHandler(.cancel)
                return
            }

            guard !browserState.isAllowedHost(url) else {
                decisionHandler(.allow)
                return
            }

            guard webView.url == nil else {
                decisionHandler(.allow)
                return
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard let url = navigationAction.request.url,
                  browserState.isAllowedHost(url) else {
                browserState.recordBlock()
                return nil
            }
            browserState.newTab(with: url)
            return nil
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            tab.isLoading = true
            tab.loadError = nil
            tab.estimatedProgress = 0
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            tab.canGoBack = webView.canGoBack
            tab.canGoForward = webView.canGoForward
            tab.hasLoadedOnce = true
            tab.loadError = nil
            if let url = webView.url {
                tab.currentURL = url
                tab.retryURL = url
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            tab.canGoBack = webView.canGoBack
            tab.canGoForward = webView.canGoForward
            tab.isLoading = false
            tab.loadError = nil
            tab.estimatedProgress = 1
            if let url = webView.url {
                tab.currentURL = url
                tab.retryURL = url
                browserState.recordHistory(
                    url: url,
                    title: webView.title ?? url.host ?? "Anime Web",
                    playbackPosition: tab.pendingPlaybackPosition
                )
                tab.pendingPlaybackPosition = 0
                browserState.saveSession()
            }
        }

        private func fail(_ error: Error, in webView: WKWebView) {
            let nsError = error as NSError
            guard nsError.domain != NSURLErrorDomain || nsError.code != NSURLErrorCancelled else { return }
            tab.canGoBack = webView.canGoBack
            tab.canGoForward = webView.canGoForward
            tab.isLoading = false
            tab.hasLoadedOnce = true
            tab.loadError = "Verifique sua conexão ou tente novamente mais tarde."
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            fail(error, in: webView)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            fail(error, in: webView)
        }
    }
}
