import Foundation

/// Saved-snapshot review only. Flags never mutate geometry, assert accuracy or
/// bind a live identifier to a different saved element.
enum ElementCheckEngine {
    struct Range:Equatable {
        var minimum:Double;var maximum:Double
        var valid:Bool { minimum.isFinite && maximum.isFinite && minimum > 0 && maximum >= minimum }
        func contains(_ value:Double) -> Bool { value.isFinite && value >= minimum && value <= maximum }
    }
    struct Settings:Equatable {
        var doorWidth = Range(minimum:0.4,maximum:2.5)
        var doorHeight = Range(minimum:1.8,maximum:3.2)
        var windowWidth = Range(minimum:0.2,maximum:5)
        var windowHeight = Range(minimum:0.2,maximum:3)
        var ceilingHeight = Range(minimum:1.8,maximum:5)
        var junctionDistance = 0.05
        var registrationResidual = 0.05
        var valid:Bool { [doorWidth,doorHeight,windowWidth,windowHeight,ceilingHeight].allSatisfy(\.valid) && junctionDistance.isFinite && (0.001...0.1).contains(junctionDistance) && registrationResidual.isFinite && registrationResidual > 0 }
    }
    enum Reason:String {
        case boundary,unclosed,lowConfidence,openingWidth,openingHeight,openingHost,heightSurrogate,possibleMerged,registration,configuration,capacity
        var title:String {
            switch self {
            case .boundary:return "Room boundary needs checking"
            case .unclosed:return "Unconnected wall endpoint"
            case .lowConfidence:return "Low-confidence observation"
            case .openingWidth:return "Opening width needs checking"
            case .openingHeight:return "Opening height needs checking"
            case .openingHost:return "Opening host alignment needs checking"
            case .heightSurrogate:return "Wall-height range needs checking; ceiling not established"
            case .possibleMerged:return "Possible room separation needs review"
            case .registration:return "Registration evidence needs checking"
            case .configuration:return "Review ranges are invalid"
            case .capacity:return "Review exceeds the supported analysis budget"
            }
        }
    }
    struct Flag:Identifiable,Equatable {
        var roomID:UUID
        var elementID:UUID?
        var wallIDs:Set<UUID>
        var reason:Reason
        var value:Double?
        var confidence:Confidence?
        var method:String
        var id:String { roomID.uuidString+"/"+(elementID?.uuidString ?? "room")+"/"+reason.rawValue }
    }
    static func flags(_ floor:ProjectLayoutRevision.Floor,settings:Settings = .init()) -> [Flag] {
        let house = floor.observationHouse,rooms = house.allRooms
        guard settings.valid else { return rooms.prefix(1).map { .init(roomID:$0.id,wallIDs:[],reason:.configuration,method:"Review configuration; no geometry changed") } }
        guard rooms.count <= 200,rooms.allSatisfy({ $0.walls.count <= 500 && $0.openings.count <= 500 && $0.floorPolygon.count <= 256 }),
              rooms.reduce(0,{ $0+$1.walls.count*$1.walls.count+$1.floorPolygon.count*$1.floorPolygon.count }) <= 2_000_000 else {
            return rooms.prefix(1).map { .init(roomID:$0.id,wallIDs:[],reason:.capacity,method:"Analysis budget exceeded; no geometry changed") }
        }
        var result:[Flag] = []
        for room in rooms {
            if room.floorPolygon.count < 3 || room.floorOutlineSource == .boundsEstimate || !Polygon2D.triangulation(room.floorPolygon).complete || !PlanBoundaryReview.issues(room).isEmpty {
                result.append(.init(roomID:room.id,wallIDs:Set(room.walls.map(\.id)),reason:.boundary,method:"Saved contour and wall support screening; not a sensor accuracy test"))
            }
            for wall in room.walls {
                if wall.confidence == .low {
                    result.append(.init(roomID:room.id,elementID:wall.id,wallIDs:[wall.id],reason:.lowConfidence,value:wall.length,confidence:wall.confidence,method:"Saved wall observation"))
                }
                let unmatched = [wall.start,wall.end].contains { point in
                    !room.walls.contains { other in other.id != wall.id && other.segment.distance(to:point) <= settings.junctionDistance }
                }
                if unmatched {
                    result.append(.init(roomID:room.id,elementID:wall.id,wallIDs:[wall.id],reason:.unclosed,value:wall.length,confidence:wall.confidence,method:"Endpoint support screening; openings or incomplete capture may explain the gap"))
                }
            }
            for opening in room.openings {
                let matchingHosts = room.walls.filter {$0.id == opening.wallID}
                let hostSupported = matchingHosts.count == 1 && matchingHosts.contains { host in
                    opening.width.isFinite && opening.width > 0 && opening.angle.isFinite &&
                    abs(cos(host.segment.angle-opening.angle)) >= cos(3 * .pi/180) &&
                    host.segment.distance(to:opening.segment.start) <= settings.junctionDistance &&
                    host.segment.distance(to:opening.segment.end) <= settings.junctionDistance
                }
                if !hostSupported {
                    result.append(.init(roomID:room.id,elementID:opening.id,wallIDs:Set(matchingHosts.map(\.id)),reason:.openingHost,
                        confidence:opening.confidence,method:"Captured opening endpoints lack one compatible saved host; review without moving original geometry"))
                }
                let hosts = opening.wallID.map { Set([$0]) } ?? []
                if opening.confidence == .low { result.append(.init(roomID:room.id,elementID:opening.id,wallIDs:hosts,reason:.lowConfidence,confidence:opening.confidence,method:"Saved opening observation; original category retained")) }
                let width = opening.kind == .door ? settings.doorWidth : settings.windowWidth
                let height = opening.kind == .door ? settings.doorHeight : settings.windowHeight
                // Generic openings are not silently treated as a door/window.
                if opening.kind != .opening {
                    if !width.contains(opening.width) { result.append(.init(roomID:room.id,elementID:opening.id,wallIDs:hosts,reason:.openingWidth,value:opening.width,confidence:opening.confidence,method:"Configured review range; original opening category retained")) }
                    if !height.contains(opening.height) { result.append(.init(roomID:room.id,elementID:opening.id,wallIDs:hosts,reason:.openingHeight,value:opening.height,confidence:opening.confidence,method:"Configured review range; original opening category retained")) }
                }
            }
            if !settings.ceilingHeight.contains(room.ceilingHeight.lowerBound) || !settings.ceilingHeight.contains(room.ceilingHeight.upperBound) {
                result.append(.init(roomID:room.id,wallIDs:[],reason:.heightSurrogate,value:room.ceilingHeight.lowerBound,method:"Saved wall-height range is a surrogate; an attic knee wall is not measured ceiling height"))
            }
            if room.joinedFromRoomIDs == nil,room.walls.count <= 100,room.floorPolygon.count <= 128,
               AdjustedRoomBoundaries.splitSupportedRooms(House(room:room)).allRooms.count > 1 {
                result.append(.init(roomID:room.id,wallIDs:Set(room.walls.map(\.id)),reason:.possibleMerged,method:"Supported split proposal only; open-plan spaces may be intentional"))
            }
        }
        for quality in RegistrationQuality.rooms(floor) {
            if let record = quality.registration,record.evidence != .redundant || record.maximum > settings.registrationResidual {
                result.append(.init(roomID:quality.id,wallIDs:[],reason:.registration,value:record.maximum,method:"Feature correspondence residual, not physical accuracy"))
            } else if let worst = quality.jointResiduals.max(),worst > settings.registrationResidual {
                result.append(.init(roomID:quality.id,wallIDs:[],reason:.registration,value:worst,method:"Joint correspondence residual, not physical accuracy"))
            }
        }
        return result.sorted { $0.id < $1.id }
    }
}
