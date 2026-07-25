import SwiftUI

extension Color {
    // MARK: - Neon palette derived from the app icon / brand photo
    // Two letters — Q (cyan) and E (magenta) — on a dark brick wall.
    // Brand colour tokens below map directly to those swatches.

    /// Electric cyan used as the primary accent (and "unlocked" state).
    static let mathPathPrimary = Color(red: 0.0, green: 1.0, blue: 1.0)

    /// Hot magenta used as the secondary accent.
    static let mathPathSecondary = Color(red: 1.0, green: 0.0, blue: 1.0)

    /// Dark brick background; complements the AccentColor asset and is the
    /// backdrop for cards that want to feel "lit by neon".
    static let mathPathBackground = Color(red: 0.10, green: 0.082, blue: 0.082)

    /// Slightly lighter surface that sits comfortably above `mathPathBackground`.
    static let mathPathSurface = Color(red: 0.176, green: 0.145, blue: 0.145)

    // MARK: - Semantic colours (kept as system hues on purpose)
    // These convey outcome, not brand, and should keep their recognisable
    // SwiftUI defaults so we don't lose instant green = success / red = error
    // affordances.

    static let mathPathSuccess = Color.green
    static let mathPathError = Color.red
    static let mathPathLocked = Color.gray
    static let mathPathUnlocked = Color(red: 0.0, green: 1.0, blue: 1.0)
    static let mathPathMastered = Color.green
    static let mathPathReview = Color.purple
}
