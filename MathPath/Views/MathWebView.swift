import SwiftUI
import WebKit

/// Renders an AI assistant message that may mix prose and LaTeX.
///
/// Uses a tiny WKWebView that loads MathJax 3 (bundled as
/// `MathPath/Resources/mathjax-chtml.js`) and typesets inline math
/// (`$...$`) and display math (`$$...$$`) inside an HTML bubble styled
/// to match the SwiftUI chat bubble.
///
/// The renderer does NOT do any client-side parsing: MathJax handles
/// math delimiters, so callers pass the AI's raw message string.
/// SwiftUI's chat history can stay a single source of truth.
public struct MathWebView: View {
    public let content: String
    public let textColorHex: String
    public let bubbleBgHex: String

    public init(
        content: String,
        textColorHex: String = "#F2F2F2",
        bubbleBgHex: String = "transparent"
    ) {
        self.content = content
        self.textColorHex = textColorHex
        self.bubbleBgHex = bubbleBgHex
    }

    public var body: some View {
        MathWebRepresentable(
            content: content,
            textColorHex: textColorHex,
            bubbleBgHex: bubbleBgHex
        )
        // Generous default height; messages longer than this scroll
        // inside the WebView. MathWebView's resize-to-fit bridge is a
        // follow-up optimisation; for v1 this avoids JS↔Swift gymnastics
        // and keeps the embed-per-bubble memory cost flat.
        .frame(height: 240)
    }
}

// MARK: - UIViewRepresentable

private struct MathWebRepresentable: UIViewRepresentable {
    let content: String
    let textColorHex: String
    let bubbleBgHex: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        // WKProcessPool shared instances were a perf trick in iOS ≤ 14;
        // Apple deprecated them in iOS 15 ("using multiple instances of
        // WKProcessPool no longer has any effect") so we just use the
        // default config and rely on the JS file / ProcessPool already
        // in place.
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        cfg.defaultWebpagePreferences = prefs

        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.scrollView.isOpaque = false
        wv.scrollView.backgroundColor = .clear
        wv.scrollView.bounces = true
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        let html = MathWebView.htmlString(
            content: content,
            textColorHex: textColorHex,
            bubbleBgHex: bubbleBgHex
        )
        if context.coordinator.lastHTML != html {
            context.coordinator.lastHTML = html
            // baseURL = bundle root so `<script src="mathjax-chtml.js">`
            // resolves to the bundled file (no network required).
            wv.loadHTMLString(html, baseURL: Bundle.main.bundleURL)
        }
    }

    final class Coordinator {
        var lastHTML: String?
    }
}

/// Shared WKProcessPool so multiple MathWebView instances reuse the
/// compiled MathJax runtime instead of re-parsing from cold every time.
private final class SharedProcessPool: NSObject, WKProcessPool {
    static let shared = SharedProcessPool()
}

// MARK: - HTML template (public for testability)

public extension MathWebView {
    /// Produce the HTML fed to the underlying WKWebView.
    ///
    /// Kept `public static` so unit tests can assert the structure
    /// without spinning up an actual `WKWebView`.
    static func htmlString(
        content: String,
        textColorHex: String,
        bubbleBgHex: String
    ) -> String {
        let safe = escapeHTML(content)
        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width,initial-scale=1,shrink-to-fit=no">
        <style>
          html, body {
            margin: 0;
            padding: 0;
            background: transparent;
            color: \(textColorHex);
            font: 15px -apple-system, system-ui, "SF Pro Text", "Helvetica Neue", sans-serif;
            line-height: 1.4;
            -webkit-text-size-adjust: 100%;
            word-wrap: break-word;
          }
          div.bubble {
            padding: 12px;
            border-radius: 14px;
            background: \(bubbleBgHex);
          }
          mjx-container {
            margin: 1px 0 !important;
            display: inline-block;
          }
          /* Tighten MathJax's default block spacing inside the bubble. */
          p, ul, ol { margin: 0 0 4px 0; }
          p:last-child { margin-bottom: 0; }
        </style>
        <script>
          window.MathJax = {
            tex: {
              inlineMath:  [['$',  '$'],  ['\\(', '\\)']],
              displayMath: [['$$', '$$'], ['\\[', '\\]']]
            },
            options: {
              enableMenu: false,
              renderActions: { addMenu: [] }
            },
            startup: { typeset: true }
          };
        </script>
        <script src="mathjax-chtml.js" async></script>
        </head>
        <body>
        <div class="bubble">\(safe)</div>
        </body>
        </html>
        """
    }

    /// Escape the four characters that can break out of an HTML context
    /// when we splice user/AI text into a `<div>`. MathJax still reads
    /// the unescaped content because it operates on the resulting DOM
    /// and re-typesets inline / display math.
    static func escapeHTML(_ s: String) -> String {
        var out = String()
        out.reserveCapacity(s.count)
        for ch in s {
            switch ch {
            case "&": out.append("&amp;")
            case "<": out.append("&lt;")
            case ">": out.append("&gt;")
            case "\"": out.append("&quot;")
            default: out.append(ch)
            }
        }
        return out
    }
}
