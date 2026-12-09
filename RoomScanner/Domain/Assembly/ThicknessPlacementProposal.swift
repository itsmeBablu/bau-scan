import Foundation

/// Explicit field-constrained placement; never presented as a match of identical
/// observed physical points. Optional derived-layout provenance was approved.
enum ThicknessPlacementProposal {
    enum Failure:Error { case invalidEvidence,ambiguousOwnership,nonparallel,unsupportedSides,lockedConflict,newOverlap,excessiveMovement }
    struct Proposal {
        var original:ProjectLayoutRevision.Floor
        var house:House
        var movedRoomIDs:Set<UUID>
        var translation:Point2D
        var fieldThickness:Double
        var originalGap:Double
        var fixedRoomID:UUID
        var fixedWallID:UUID
        var movingRoomID:UUID
        var movingWallID:UUID
    }
    struct Pose:Codable,Equatable { var roomID:UUID;var before:Transform2D;var after:Transform2D }
    struct Record:Codable,Equatable,Identifiable {
        var id:UUID
        var fixedRoomID:UUID
        var fixedWallID:UUID
        var movingRoomID:UUID
        var movingWallID:UUID
        var poses:[Pose]
        var translation:Point2D
        var fieldThickness:Double
        var originalGap:Double
        var invalidatedRegistrations:[RoomFeatureAlignment.Record]
        var source = "entered"
        var method = "userConfirmedFieldThicknessPlacement"
        var accuracyMm:Double? = nil
        var deviceValidationPending = true
        func validate(in floor:ProjectLayoutRevision.Floor) throws {
            let rooms = floor.house.allRooms
            guard source == "entered",method == "userConfirmedFieldThicknessPlacement",accuracyMm == nil,deviceValidationPending,
                  fixedRoomID != movingRoomID,fixedWallID != movingWallID,
                  rooms.contains(where:{$0.id == fixedRoomID && $0.walls.contains(where:{$0.id == fixedWallID})}),
                  rooms.contains(where:{$0.id == movingRoomID && $0.walls.contains(where:{$0.id == movingWallID})}),
                  !poses.isEmpty,poses.count <= 30,Set(poses.map(\.roomID)).count == poses.count,
                  poses.contains(where:{$0.roomID == movingRoomID}),!poses.contains(where:{$0.roomID == fixedRoomID}),
                  fieldThickness.isFinite,(0.02...0.5).contains(fieldThickness),originalGap.isFinite,(0.01...0.5).contains(originalGap),
                  translation.x.isFinite,translation.y.isFinite,translation.length <= 0.5,
                  abs(translation.length-abs(fieldThickness-originalGap)) <= 1e-8,
                  invalidatedRegistrations.count <= 200 else { throw Failure.invalidEvidence }
            for pose in poses {
                guard rooms.contains(where:{$0.id == pose.roomID}),
                      [pose.before.translation.x,pose.before.translation.y,pose.after.translation.x,pose.after.translation.y,pose.before.rotation,pose.after.rotation].allSatisfy({$0.isFinite && abs($0) < 100_000}),
                      pose.before.rotation == pose.after.rotation,
                      (pose.after.translation-pose.before.translation).distance(to:translation) <= 1e-8 else { throw Failure.invalidEvidence }
            }
            for registration in invalidatedRegistrations {
                try registration.validate()
                let retained = Set(rooms.flatMap { [$0.id,$0.sourceCaptureID ?? $0.id] })
                guard floor.sources.contains(registration.source),Set(registration.roomIDs).isSubset(of:retained) else { throw Failure.invalidEvidence }
            }
        }
    }
    static func applying(_ proposal:Proposal,to floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        guard floor == proposal.original else { throw ProjectLayoutStore.Failure.stale }
        // Recompute from the accepted evidence; a caller cannot substitute an
        // arbitrary preview house or room ownership at Apply time.
        let verified = try propose(floor,fixedRoomID:proposal.fixedRoomID,fixedWallID:proposal.fixedWallID,movingRoomID:proposal.movingRoomID,movingWallID:proposal.movingWallID)
        guard verified.house == proposal.house,verified.movedRoomIDs == proposal.movedRoomIDs else { throw Failure.invalidEvidence }
        let ids = Set(floor.house.allRooms.filter { proposal.movedRoomIDs.contains($0.id) }.flatMap { [$0.id,$0.sourceCaptureID ?? $0.id] })
        let invalidated = (floor.roomRegistrations ?? []).filter { !Set($0.roomIDs).isDisjoint(with:ids) }
        let poses = floor.house.allRooms.filter { proposal.movedRoomIDs.contains($0.id) }.sorted { $0.id.uuidString < $1.id.uuidString }.map { room in
            Pose(roomID:room.id,before:room.transform,after:.init(translation:room.transform.translation+verified.translation,rotation:room.transform.rotation))
        }
        var result = floor;result.house = verified.house
        result.roomRegistrations = result.roomRegistrations?.filter { Set($0.roomIDs).isDisjoint(with:ids) }
        result.wallMeasurements = result.wallMeasurements?.map { value in
            guard value.source == .estimatedFromBothRooms,!value.locked,!Set(value.roomIDs).isDisjoint(with:proposal.movedRoomIDs) else { return value }
            var value = value;value.source = .assumed;value.spread = nil;return value
        }
        let record = Record(id:UUID(),fixedRoomID:proposal.fixedRoomID,fixedWallID:proposal.fixedWallID,movingRoomID:proposal.movingRoomID,movingWallID:proposal.movingWallID,poses:poses,translation:verified.translation,fieldThickness:verified.fieldThickness,originalGap:verified.originalGap,invalidatedRegistrations:invalidated)
        try record.validate(in:result)
        result.fieldPlacementCorrections = (floor.fieldPlacementCorrections ?? [])+[record]
        return result
    }
    static func propose(_ floor:ProjectLayoutRevision.Floor,fixedRoomID:UUID,fixedWallID:UUID,movingRoomID:UUID,movingWallID:UUID) throws -> Proposal {
        let house = floor.observationHouse,pair:Set<UUID> = [fixedWallID,movingWallID]
        guard floor.jointPlacement == nil,fixedRoomID != movingRoomID,pair.count == 2,
              house.allRooms.count <= 30,house.allRooms.allSatisfy({ (3...64).contains($0.floorPolygon.count) && Polygon2D.triangulation($0.floorPolygon).complete }),
              let fixed = house.allRooms.first(where:{$0.id == fixedRoomID}),let moving = house.allRooms.first(where:{$0.id == movingRoomID}),
              fixed.story == moving.story,
              let a = fixed.walls.first(where:{$0.id == fixedWallID}),let b = moving.walls.first(where:{$0.id == movingWallID}),
              a.confidence >= .medium,b.confidence >= .medium else { throw Failure.invalidEvidence }
        let values = (floor.wallMeasurements ?? []).filter { $0.locked && $0.source == .manuallyVerified && !Set($0.wallIDs).isDisjoint(with:pair) }
        guard !values.isEmpty,let thickness = values.first?.thickness,thickness.isFinite,(0.02...0.5).contains(thickness),
              values.allSatisfy({ value in value.thickness == thickness && !value.roomIDs.isEmpty && Set(value.roomIDs).isSubset(of:[fixedRoomID,movingRoomID]) && Set(value.wallIDs).isSubset(of:pair) &&
                  (!value.wallIDs.contains(fixedWallID) || value.roomIDs.contains(fixedRoomID)) && (!value.wallIDs.contains(movingWallID) || value.roomIDs.contains(movingRoomID)) }) else { throw Failure.invalidEvidence }
        let groups = try JointRoomPlacement.groups(floor)
        guard let group = groups.first(where:{$0.roomIDs.contains(movingRoomID)}),!group.roomIDs.contains(fixedRoomID) else { throw Failure.ambiguousOwnership }
        for value in floor.wallMeasurements ?? [] where value.locked && !Set(value.roomIDs).isDisjoint(with:group.roomIDs) && value.roomIDs.contains(where:{!group.roomIDs.contains($0)}) {
            guard value.source == .manuallyVerified,Set(value.wallIDs).isSubset(of:pair),value.thickness == thickness else { throw Failure.lockedConflict }
        }
        let first = Segment2D(start:fixed.transform.apply(a.start),end:fixed.transform.apply(a.end))
        let second = Segment2D(start:moving.transform.apply(b.start),end:moving.transform.apply(b.end))
        // A translation cannot make tapered/nonparallel faces span one exact
        // field thickness. Such evidence needs a fuller placement review.
        guard abs(cos(first.angle-second.angle)) >= cos(0.1 * .pi/180),first.length >= 0.3,second.length >= 0.3 else { throw Failure.nonparallel }
        let n = first.leftNormal,d = first.direction,offset = second.midpoint-first.midpoint,signedGap = offset.x*n.x+offset.y*n.y
        func projection(_ p:Point2D) -> Double { let v = p-first.start;return v.x*d.x+v.y*d.y }
        let overlap = min(first.length,max(projection(second.start),projection(second.end)))-max(0,min(projection(second.start),projection(second.end)))
        let fixedPolygon = fixed.floorPolygon.map(fixed.transform.apply),movingPolygon = moving.floorPolygon.map(moving.transform.apply)
        guard overlap >= 0.3,(0.01...0.5).contains(abs(signedGap)) else { throw Failure.unsupportedSides }
        let outward = n*(signedGap > 0 ? 1 : -1)
        guard !Polygon2D.contains(fixedPolygon,first.midpoint+outward*0.02),Polygon2D.contains(fixedPolygon,first.midpoint-outward*0.02),
              Polygon2D.contains(movingPolygon,second.midpoint+outward*0.02),!Polygon2D.contains(movingPolygon,second.midpoint-outward*0.02) else { throw Failure.unsupportedSides }
        let delta = outward*(thickness-abs(signedGap))
        guard delta.length.isFinite,delta.length <= 0.5 else { throw Failure.excessiveMovement }
        var preview = house
        for si in preview.stories.indices { for ri in preview.stories[si].rooms.indices where group.roomIDs.contains(preview.stories[si].rooms[ri].id) {
            preview.stories[si].rooms[ri].transform.translation = preview.stories[si].rooms[ri].transform.translation+delta
        } }
        for old in house.allRooms where group.roomIDs.contains(old.id) {
            let polygon = old.floorPolygon.map(old.transform.apply)
            for other in house.allRooms where !group.roomIDs.contains(other.id) {
                let target = other.floorPolygon.map(other.transform.apply)
                let before = Polygon2D.intersectionArea([polygon,target]),after = Polygon2D.intersectionArea([polygon.map { $0+delta },target])
                guard after <= max(0.000001,before+0.000001) else { throw Failure.newOverlap }
            }
        }
        return .init(original:floor,house:preview,movedRoomIDs:group.roomIDs,translation:delta,fieldThickness:thickness,originalGap:abs(signedGap),fixedRoomID:fixedRoomID,fixedWallID:fixedWallID,movingRoomID:movingRoomID,movingWallID:movingWallID)
    }
}
