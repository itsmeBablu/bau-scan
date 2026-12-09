import Foundation

/// Explicitly select one observed opening as the authoritative dimensions and
/// along-wall position. Original IDs and each room's own finished-face host stay.
enum SharedOpeningCorrection {
    enum Failure:Error { case ambiguous, unsupportedHost, outsideHost }
    struct Record:Codable,Equatable {
        var first:UUID;var second:UUID;var chosenObservation:UUID
        var method = "userConfirmedOpeningObservation"
        var accuracyMm:Double? = nil
    }
    struct Proposal:Equatable { var original:ProjectLayoutRevision.Floor;var adjusted:ProjectLayoutRevision.Floor }
    static func propose(_ floor:ProjectLayoutRevision.Floor,first:UUID,second:UUID,chosen:UUID) throws -> Proposal {
        guard first != second,[first,second].contains(chosen),SharedOpeningReview.issues(floor.architecturalHouse).contains(where:{Set([$0.first,$0.second]) == Set([first,second])}) else { throw Failure.ambiguous }
        let house = floor.observationHouse
        let owners = house.allRooms.filter { $0.openings.contains(where:{$0.id == chosen}) }
        guard owners.count == 1,let owner = owners.first,let opening = owner.openings.first(where:{$0.id == chosen}),let host = owner.wall(withID:opening.wallID) else { throw Failure.unsupportedHost }
        let worldCenter = owner.transform.apply(opening.center),worldDirection = Segment2D(start:owner.transform.apply(host.start),end:owner.transform.apply(host.end)).direction
        var result = floor
        for si in result.house.stories.indices { for ri in result.house.stories[si].rooms.indices {
            var room = result.house.stories[si].rooms[ri]
            guard !Set(floor.alternativeRoomIDs ?? []).contains(room.id) else { continue }
            for oi in room.openings.indices where [first,second].contains(room.openings[oi].id) {
                guard let ownHost = room.wall(withID:room.openings[oi].wallID) else { throw Failure.unsupportedHost }
                let segment = Segment2D(start:room.transform.apply(ownHost.start),end:room.transform.apply(ownHost.end))
                guard abs(worldDirection.x*segment.direction.x+worldDirection.y*segment.direction.y) >= cos(3 * .pi/180) else { throw Failure.unsupportedHost }
                let center = segment.closestPoint(to:worldCenter)
                let inverse = Transform2D(translation:.zero,rotation:-room.transform.rotation)
                let local = inverse.apply(center-room.transform.translation)
                var corrected = room.openings[oi]
                corrected.center = local;corrected.width = opening.width;corrected.height = opening.height
                corrected.sillHeight = opening.sillHeight;corrected.kind = opening.kind
                let a = ownHost.segment.angle
                corrected.angle = cos(a-corrected.angle) >= 0 ? a : a + .pi
                guard ownHost.segment.distance(to:corrected.segment.start) <= 0.001,ownHost.segment.distance(to:corrected.segment.end) <= 0.001,
                      corrected.sillHeight+corrected.height <= ownHost.height+0.01 else { throw Failure.outsideHost }
                room.openings[oi] = corrected
            }
            result.house.stories[si].rooms[ri] = room
        } }
        let record = Record(first:first,second:second,chosenObservation:chosen)
        result.openingResolutions = (floor.openingResolutions ?? []).filter { Set([$0.first,$0.second]) != Set([first,second]) }+[record]
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[result],unresolved:[]).validate()
        return .init(original:floor,adjusted:result)
    }
}
