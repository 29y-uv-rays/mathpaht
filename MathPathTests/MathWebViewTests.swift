import XCTest
@testable import MathPath

final class MathWebViewTests: XCTestCase {

    func test_htmlString_includesUntouchedMessageContent() {
        let html = MathWebView.htmlString(
            content: "Use $x = 4$ here.",
            textColorHex: "#ffffff",
            bubbleBgHex: "#101010"
        )
        XCTAssertTrue(
            html.contains("Use $x = 4$ here."),
            "HTML template must splice the assistant message verbatim so MathJax can typeset it"
        )
    }

    func test_htmlString_referencesMathJaxScript() {
        let html = MathWebView.htmlString(
            content: "anything",
            textColorHex: "#ffffff",
            bubbleBgHex: "#101010"
        )
        XCTAssertTrue(html.contains("mathjax-chhtml.js"),
                      "HTML must load the bundled MathJax runtime via a relative script src")
        // Should not pull from a CDN — the AI tutor already needs the
        // internet, but the renderer must work offline too.
        XCTAssertFalse(html.contains("https://cdn."))
        XCTAssertFalse(html.contains("http://"))
    }

    func test_htmlString_registersBothInlineAndDisplayMath() {
        let html = MathWebView.htmlString(
            content: "irrelevant",
            textColorHex: "#ffffff",
            bubbleBgHex: "#101010"
        )
        XCTAssertTrue(html.contains("inlineMath"))
        XCTAssertTrue(html.contains("displayMath"))
        XCTAssertTrue(html.contains("'$','$'"))
        XCTAssertTrue(html.contains("'$$','$$'"))
    }

    func test_htmlString_escapesHtmlSpecialCharsInContent() {
        let html = MathWebView.htmlString(
            content: "<script>alert(1)</script> $x = 1$",
            textColorHex: "#ffffff",
            bubbleBgHex: "#101010"
        )
        XCTAssertFalse(html.contains("<script>alert(1)</script>"),
                       "raw <script> from the AI reply must NOT make it into the DOM")
        XCTAssertTrue(html.contains("&lt;script&gt;"))
        XCTAssertTrue(html.contains("$x = 1$"),
                      "math delimiters survive escaping")
    }

    func test_escapeHTML_isIdempotentForAmpersand() {
        XCTAssertEqual(
            MathWebView.escapeHTML("Tom & Jerry"),
            "Tom &amp; Jerry"
        )
        XCTAssertEqual(
            MathWebView.escapeHTML("\"quotes\""),
            "&quot;quotes&quot;"
        )
    }
}
