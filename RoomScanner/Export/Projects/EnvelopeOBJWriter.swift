import Foundation

/// Polygon faces retain source identity and interior Y-up metre coordinates.
/// Opening loops remain explicit line groups until their host has been cut.
enum EnvelopeOBJWriter {
    static func data(_ envelope:ArchitecturalEnvelope,openings:[InclinedOpening] = [],elevation:Double = 0) throws -> Data {
        guard elevation.isFinite else { throw CocoaError(.fileWriteInvalidFileName) }
        var lines = ["# dWalkScan interior architectural faces; metres; Y up"],offset = 1
        func number(_ value:Double) -> String { String(format:"%.9f",locale:Locale(identifier:"en_US_POSIX"),value) }
        for face in envelope.faces {
            guard face.vertices.count >= 3,face.vertices.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else { throw CocoaError(.fileReadCorruptFile) }
            lines.append("g face_"+face.id.uuidString)
            for polygon in try EnvelopeOpeningCuts.polygons(face:face,openings:openings) {
                lines += polygon.map { "v \(number($0.x)) \(number($0.y+elevation)) \(number($0.z))" }
                lines.append("f "+polygon.indices.map { String(offset+$0) }.joined(separator:" "))
                offset += polygon.count
            }
        }
        for opening in openings where opening.confirmed {
            guard let host = envelope.faces.first(where:{ $0.id == opening.hostFaceID }) else { throw CocoaError(.fileReadCorruptFile) }
            _ = try opening.measure(host:host)
            lines.append((opening.isDoor ? "g polygon_door_" : "g roof_window_")+opening.id.uuidString)
            lines += opening.corners.map { "v \(number($0.x)) \(number($0.y+elevation)) \(number($0.z))" }
            lines.append("l "+((Array(opening.corners.indices)+[0]).map { String(offset+$0) }.joined(separator:" ")))
            offset += opening.corners.count
        }
        return Data((lines.joined(separator:"\n")+"\n").utf8)
    }
}
