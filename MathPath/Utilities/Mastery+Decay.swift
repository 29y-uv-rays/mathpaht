import Foundation

extension Mastery {
    var decayedScore: Double {
        let daysSince = max(0, Date().timeIntervalSince(lastPracticedAt) / 86400)
        let decayFactor = exp(-decayRate * daysSince)
        return score * decayFactor
    }
}
