import Foundation
import simd

/// Explicit saved-corner correspondence for a separately owned measurement
/// session. A good synthetic fit does not establish physical accuracy.
enum TapMeasurementAlignment {
    enum Failure:Error { case insufficientEvidence,inconsistentEvidence }
    struct Anchor:Identifiable,Equatable { var id:Int;var position:TechnicalPoint3;var wallIDs:[UUID];var labelKey:String = "Saved floor corner" }
    struct Preview {
        let session:ElementMeasurement.Session
        let snapshot:ElementReview.Snapshot
        let hits:[ElementMeasurement.Hit]
        fileprivate init(session:ElementMeasurement.Session,snapshot:ElementReview.Snapshot,hits:[ElementMeasurement.Hit]) { self.session = session;self.snapshot = snapshot;self.hits = hits }
    }
    static func anchors(_ room:FloorPlan) -> [Anchor] {
        guard (3...1000).contains(room.floorPolygon.count),room.walls.count <= 2000,room.openings.count <= 1000,
              Polygon2D.triangulation(room.floorPolygon).complete else { return [] }
        var result:[Anchor] = []
        func append(_ local:Point2D,height:Double,walls:[UUID],label:String) {
            let p = room.transform.apply(local),position = TechnicalPoint3(x:p.x,y:height,z:-p.y)
            guard result.count < 128,[position.x,position.y,position.z].allSatisfy({$0.isFinite && abs($0) < 100_000}),
                  !result.contains(where:{$0.position.distance(to:position) < 1e-5}) else { return }
            result.append(.init(id:result.count,position:position,wallIDs:walls,labelKey:label))
        }
        for (index,corner) in room.floorPolygon.enumerated() {
            let before = room.floorPolygon[(index+room.floorPolygon.count-1)%room.floorPolygon.count]-corner,after = room.floorPolygon[(index+1)%room.floorPolygon.count]-corner
            guard before.length > 1e-5,after.length > 1e-5,abs(before.x*after.y-before.y*after.x)/(before.length*after.length) > sin(10 * Double.pi/180) else { continue }
            let supporting = room.walls.filter { $0.confidence >= .medium && $0.length >= 0.1 && min($0.start.distance(to:corner),$0.end.distance(to:corner)) <= 0.03 }
            let independent = supporting.indices.contains { i in supporting.indices.contains { j in j > i && abs(sin(supporting[i].segment.angle-supporting[j].segment.angle)) > sin(10 * Double.pi/180) } }
            // Legacy/bounds-derived outlines can contribute only a corner that
            // is independently supported by two observed nonparallel wall ends.
            guard room.floorOutlineSource == .capturedSurface || independent else { continue }
            append(corner,height:0,walls:supporting.map(\.id).sorted {$0.uuidString < $1.uuidString},label:"Saved floor corner")
        }
        // Door/window frame corners support curved rooms and scans with no
        // reliable floor contour. These are native scan estimates, not verified
        // jamb measurements; the user must identify the corresponding corner.
        for opening in room.openings.sorted(by:{$0.id.uuidString < $1.id.uuidString}) where opening.confidence >= .medium {
            guard let wall = room.wall(withID:opening.wallID),wall.confidence >= .medium,
                  opening.width.isFinite,opening.height.isFinite,opening.sillHeight.isFinite,
                  opening.width > 0.05,opening.height > 0.05,opening.sillHeight >= 0,opening.height+opening.sillHeight < 100,
                  wall.segment.distance(to:opening.segment.start) <= 0.05,wall.segment.distance(to:opening.segment.end) <= 0.05 else { continue }
            for point in [opening.segment.start,opening.segment.end] { append(point,height:opening.sillHeight,walls:[wall.id],label:"Saved lower frame corner") }
            for point in [opening.segment.start,opening.segment.end] { append(point,height:opening.sillHeight+opening.height,walls:[wall.id],label:"Saved upper frame corner") }
        }
        return result
    }
    static func preview(session:ElementMeasurement.Session,snapshot:ElementReview.Snapshot,anchorIDs:[Int],hits:[ElementMeasurement.Hit]) throws -> Preview {
        guard session.alignment == .unbound,(3...12).contains(hits.count),hits.count == anchorIDs.count,Set(anchorIDs).count == anchorIDs.count else { throw Failure.insufficientEvidence }
        try session.validate(snapshots:[])
        let points = anchors(snapshot.room)
        var matches:[EnvelopeRegistration.Match] = []
        for i in hits.indices {
            try hits[i].validate()
            guard i == 0 || hits[i].frameTime >= hits[i-1].frameTime,
                  let anchor = points.first(where:{$0.id == anchorIDs[i]}) else { throw Failure.inconsistentEvidence }
            matches.append(.init(survey:hits[i].position,architecture:anchor.position))
        }
        let fit = try EnvelopeRegistration.solve(matches)
        // Both AR world tracking and the saved plan use gravity-aligned Y-up.
        // Reject reflected/inverted planar matches and spurious tilted fits.
        guard fit.maximumResidual <= 0.05,fit.rotation[1].y >= cos(5 * Double.pi/180) else { throw Failure.inconsistentEvidence }
        var aligned = session;aligned.alignment = .confirmedRigid;aligned.snapshotID = snapshot.id
        aligned.matches = matches;aligned.pose = .init(fit);aligned.maximumResidual = fit.maximumResidual
        try aligned.validate(snapshots:[snapshot])
        return .init(session:aligned,snapshot:snapshot,hits:hits)
    }
}
