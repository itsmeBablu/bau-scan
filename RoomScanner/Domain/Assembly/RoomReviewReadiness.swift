import Foundation

/// Architectural evidence only. No timer, walking-distance or loop input exists.
enum RoomReviewReadiness {
    enum Category:String,Codable { case wall,corner,openingEdge,ceiling,wallSlopeJunction,ridge,roofWindowEdge }
    struct Feature:Codable,Equatable,Identifiable {
        var id:UUID
        var category:Category
        var supported:Bool
        var conflict:Bool
        var instruction:String
    }
    struct Evidence:Codable,Equatable {
        var trackingStable:Bool
        var boundaryConsistent:Bool
        /// False means the envelope inventory is incomplete, not an empty room.
        var architecturalInventoryComplete:Bool
        var features:[Feature]
    }
    struct Status:Equatable {
        var ready:Bool
        var text:String
        var focusedFeature:UUID?
        var instruction:String?
    }
    static func evaluate(_ evidence:Evidence) -> Status {
        let missing = evidence.features.first(where: { $0.conflict }) ?? evidence.features.first(where: { !$0.supported })
        let categories = Set(evidence.features.map(\.category))
        let ready = evidence.trackingStable && evidence.boundaryConsistent && evidence.architecturalInventoryComplete &&
            categories.contains(.wall) && categories.contains(.corner) && categories.contains(.ceiling) && missing == nil
        let instruction = !evidence.trackingStable ? "Move slowly until tracking stabilizes" : missing?.instruction
        return .init(ready:ready,text:ready ? "Room ready for review" : "Scanning",focusedFeature:missing?.id,instruction:instruction)
    }
}
