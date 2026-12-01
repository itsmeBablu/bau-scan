import Foundation

/// Registered fallbacks only: explicit user choices always win.
enum AppDefaults {
    static func register(in defaults:UserDefaults = .standard,isPhone:Bool) {
        defaults.register(defaults:[
            "ui.projects.layout":"list",
            "ui.houseLibrary.layout":isPhone ? "fullWidth" : "grid",
            "ui.technicalLibrary.layout":isPhone ? "fullWidth" : "grid",
            "ui.studioLibrary.layout":isPhone ? "fullWidth" : "grid",
            "ui.appearance":"system", AppLanguage.preferenceKey:"system",
            "measurementUnit":"m", "measurementDecimalPlaces":2
        ])
    }
}
