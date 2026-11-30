import Foundation

/// Retires only the opt-in villa shipped in the previous build. Names are never
/// used as identity; normal projects and references shared with them are retained.
enum RetiredDemoRemoval {
    static func remove(root:URL,roots:[String:URL]) throws {
        var index = try ProjectIndexStore.read(root:root)
        let ids = index.projects.filter { $0.details?.demoIdentifier == "three-floor-villa-v1" }.map(\.id)
        for id in ids {
            index = try ProjectPrivacyStore.delete(index:index,roots:roots,catalogueRoot:root,projectID:id)
        }
    }
}
