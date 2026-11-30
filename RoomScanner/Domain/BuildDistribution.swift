import Foundation

/// Release presentation is distinct from local/test account configuration.
enum BuildDistribution {
    static var isAppStore:Bool {
        #if DWALK_APP_STORE
        true
        #else
        false
        #endif
    }
    static let supportEmail = "kanala.babureddy@gmail.com"
    static let supportURL = URL(string:"mailto:kanala.babureddy@gmail.com")!
}
