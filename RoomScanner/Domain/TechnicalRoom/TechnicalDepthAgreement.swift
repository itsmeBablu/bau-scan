import Foundation

/// Reject grossly unstable picks; these thresholds are heuristics, not accuracy bounds.
enum TechnicalDepthAgreement {
    enum Result:Equatable { case supported,unavailable,inconsistent }
    static func assess(expectedMetres:Double,samples:[Double]) -> Result {
        guard expectedMetres.isFinite,expectedMetres > 0 else { return .inconsistent }
        let valid = samples.filter { $0.isFinite && $0 > 0 }.sorted()
        guard valid.count >= 3 else { return .unavailable }
        let median = valid[valid.count/2]
        guard let low = valid.first,let high = valid.last,high-low <= 0.08,abs(median-expectedMetres) <= 0.08 else { return .inconsistent }
        return .supported
    }
}
