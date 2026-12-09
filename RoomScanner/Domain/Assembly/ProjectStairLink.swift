import Foundation

struct ProjectStairLink:Codable,Equatable,Identifiable {
    var id:UUID
    var lowerFloorID:UUID
    var upperFloorID:UUID
    var lowerLandingID:UUID
    var upperLandingID:UUID
    var flightID:UUID?
    func validate(floors:[ProjectLayoutRevision.Floor]) throws {
        guard lowerFloorID != upperFloorID,
              let lower = floors.first(where:{ $0.id == lowerFloorID }),
              let upper = floors.first(where:{ $0.id == upperFloorID }),lower.order < upper.order,
              lower.architecturalFeatures?.contains(where:{ $0.id == lowerLandingID && $0.kind == .landing }) == true,
              upper.architecturalFeatures?.contains(where:{ $0.id == upperLandingID && $0.kind == .landing }) == true else { throw CocoaError(.fileReadCorruptFile) }
        if let low = lower.elevation,let high = upper.elevation,high <= low { throw CocoaError(.fileReadCorruptFile) }
        if let flightID {
            guard floors.flatMap({ $0.architecturalFeatures ?? [] }).contains(where:{ $0.id == flightID && $0.kind == .stairFlight }) else { throw CocoaError(.fileReadCorruptFile) }
        }
    }
}
