//
//  PictureInPictureController.swift
//  Anime Web
//

import WebKit

/// Solicita Picture-in-Picture ao elemento de vídeo que já está tocando na
/// própria página. Não lê URLs de vídeo, não modifica o player e não burla DRM.
enum PictureInPictureController {
    static func request(in webView: WKWebView?) {
        guard let webView else { return }
        webView.evaluateJavaScript("""
        (function () {
          if (typeof window.__animeWebEnterPiP === 'function') {
            window.__animeWebEnterPiP();
          } else {
            var videos = document.querySelectorAll('video');
            for (var i = 0; i < videos.length; i++) {
              var video = videos[i];
              if (video.paused || video.ended) { continue; }
              if (typeof video.webkitSetPresentationMode === 'function') {
                video.webkitSetPresentationMode('picture-in-picture');
              } else if (typeof video.requestPictureInPicture === 'function') {
                var request = video.requestPictureInPicture();
                if (request && typeof request.catch === 'function') {
                  request.catch(function () {});
                }
              }
              break;
            }
          }
          return null;
        })();
        """) { _, _ in }
    }
}
