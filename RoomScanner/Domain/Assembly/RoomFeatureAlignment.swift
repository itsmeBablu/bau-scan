import Foundation

/// Proper rigid registration: never scales, shears, mirrors or edits a room.
/// A wall direction alone is deliberately not accepted as a correspondence.
enum RoomFeatureAlignment {
    enum Failure:Error { case insufficientEvidence, inconsistentEvidence }
    struct Match:Codable,Equatable {
        var local:Point2D
        var floor:Point2D
    }
    struct Result:Equatable {
        var transform:Transform2D
        var rmsResidual:Double
        var maximumResidual:Double
    }
    static func solve(_ matches:[Match],maximumResidual:Double = 0.1) throws -> Result {
        guard matches.count >= 2,matches.count <= 1000,maximumResidual.isFinite,maximumResidual > 0,
              matches.allSatisfy({ $0.local.x.isFinite && $0.local.y.isFinite && $0.floor.x.isFinite && $0.floor.y.isFinite }) else { throw Failure.insufficientEvidence }
        let count = Double(matches.count)
        let local = matches.reduce(Point2D.zero) { $0+$1.local }*(1/count)
        let floor = matches.reduce(Point2D.zero) { $0+$1.floor }*(1/count)
        var dot = 0.0,cross = 0.0,localEnergy = 0.0,floorEnergy = 0.0
        for match in matches {
            let a = match.local-local,b = match.floor-floor
            dot += a.x*b.x+a.y*b.y; cross += a.x*b.y-a.y*b.x
            localEnergy += a.x*a.x+a.y*a.y; floorEnergy += b.x*b.x+b.y*b.y
        }
        guard localEnergy >= 0.02,floorEnergy >= 0.02,hypot(dot,cross) > 1e-8 else { throw Failure.insufficientEvidence }
        let angle = atan2(cross,dot)
        let rotation = Transform2D(translation:.zero,rotation:angle)
        let transform = Transform2D(translation:floor-rotation.apply(local),rotation:angle)
        let residuals = matches.map { transform.apply($0.local).distance(to:$0.floor) }
        let worst = residuals.max() ?? .infinity
        guard worst <= maximumResidual else { throw Failure.inconsistentEvidence }
        return Result(transform:transform,rmsResidual:sqrt(residuals.reduce(0) { $0+$1*$1 }/count),maximumResidual:worst)
    }
    static func rotatedPreview(_ house:House,radians:Double) -> House {
        guard radians.isFinite else { return house }
        let rotation = Transform2D(translation:.zero,rotation:radians)
        var result = house
        for si in result.stories.indices { for ri in result.stories[si].rooms.indices {
            let original = result.stories[si].rooms[ri].transform
            result.stories[si].rooms[ri].transform = .init(translation:rotation.apply(original.translation),rotation:original.rotation+radians)
        } }
        return result
    }
    /// Shortest rotation (radians, in [-pi/4, pi/4]) aligning dominant orthogonal walls to X/Y axes.
    static func orthogonalSnapAngle(_ house:House) -> Double {
        var cosSum = 0.0,sinSum = 0.0
        for room in house.allRooms {
            for wall in room.walls {
                let len = wall.length
                guard len.isFinite,len > 0.05 else { continue }
                let theta = wall.segment.angle + room.transform.rotation
                cosSum += len*cos(4*theta)
                sinSum += len*sin(4*theta)
            }
        }
        guard hypot(cosSum,sinSum) > 1e-6 else { return 0 }
        return -atan2(sinSum,cosSum)/4
    }

}

extension RoomFeatureAlignment {
    struct Proposal:Identifiable {
        var id:Int
        var matches:[Match]
        var result:Result
        var supportingCorners:Int
    }
    /// A doorway provides position and direction, but is never sufficient by
    /// itself. Require a separate non-collinear observed corner before offering
    /// a proposal. Symmetric alternatives remain separate for user review.
    static func proposals(candidate:House,floor:House,tolerance:Double = 0.08) -> [Proposal] {
        guard candidate.allRooms.count <= 64,floor.allRooms.count <= 64,
              candidate.allRooms.reduce(0, { $0+$1.walls.count }) <= 512,
              floor.allRooms.reduce(0, { $0+$1.walls.count }) <= 512,
              candidate.stories.count == 1,floor.stories.count == 1,tolerance.isFinite,(0.005...0.1).contains(tolerance) else { return [] }
        func corners(_ house:House) -> [Point2D] {
            var points:[Point2D] = []
            for room in house.allRooms {
                let walls = room.walls.filter { $0.confidence >= .medium }
                for i in walls.indices { for j in walls.indices where j > i {
                    let a = walls[i].segment.direction,b = walls[j].segment.direction
                    guard abs(a.x*b.y-a.y*b.x) > sin(15 * .pi/180) else { continue }
                    for p in [walls[i].start,walls[i].end] {
                        if [walls[j].start,walls[j].end].contains(where:{$0.distance(to:p) <= 0.03}) {
                            let world = room.transform.apply(p)
                            if !points.contains(where:{$0.distance(to:world) < 0.03}) { points.append(world) }
                        }
                    }
                } }
            }
            return points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        }
        func doors(_ house:House) -> [Segment2D] {
            house.allRooms.flatMap { room in
                room.openings.filter { $0.kind == .door && $0.confidence >= .medium && $0.width >= 0.4 && $0.width <= 3 }.sorted { $0.id.uuidString < $1.id.uuidString }.map {
                    Segment2D(start:room.transform.apply($0.segment.start),end:room.transform.apply($0.segment.end))
                }
            }
        }
        let localCorners = corners(candidate),floorCorners = corners(floor),localDoors = doors(candidate),floorDoors = doors(floor)
        // Bounded work; never silently truncate evidence and call it decisive.
        guard localCorners.count <= 256,floorCorners.count <= 256,localDoors.count <= 32,floorDoors.count <= 32 else { return [] }
        var results:[Proposal] = []
        for a in localDoors { for b in floorDoors where abs(a.length-b.length) <= tolerance {
            for reverse in [false,true] {
                var matches = [Match(local:a.start,floor:reverse ? b.end : b.start),Match(local:a.end,floor:reverse ? b.start : b.end)]
                guard let seed = try? solve(matches,maximumResidual:tolerance) else { continue }
                var used = Set<Int>()
                for corner in localCorners {
                    let delta = corner-a.start
                    guard abs(delta.x*a.direction.y-delta.y*a.direction.x) > 0.2 else { continue }
                    let transformed = seed.transform.apply(corner)
                    let nearby = floorCorners.indices.filter { !used.contains($0) && floorCorners[$0].distance(to:transformed) <= tolerance }
                    guard nearby.count == 1,let index = nearby.first else { continue }
                    used.insert(index);matches.append(.init(local:corner,floor:floorCorners[index]))
                }
                guard matches.count >= 3,let result = try? solve(matches,maximumResidual:tolerance) else { continue }
                if results.contains(where:{ old in
                    old.result.transform.translation.distance(to:result.transform.translation) < 0.03 && abs(sin(old.result.transform.rotation-result.transform.rotation)) < 0.01 && cos(old.result.transform.rotation-result.transform.rotation) > 0
                }) { continue }
                results.append(.init(id:results.count,matches:matches,result:result,supportingCorners:matches.count-2))
            }
        } }
        return results.sorted { $0.supportingCorners == $1.supportingCorners ? $0.result.rmsResidual < $1.result.rmsResidual : $0.supportingCorners > $1.supportingCorners }
    }
}

extension RoomFeatureAlignment {
    struct Record:Codable,Equatable {
        var source:ProjectReference
        var roomIDs:[UUID]
        var matches:[Match]
        var transform:Transform2D
        var maximumResidual:Double
        func validate() throws {
            guard !roomIDs.isEmpty,Set(roomIDs).count == roomIDs.count,
                  maximumResidual.isFinite,(0...0.1).contains(maximumResidual),
                  transform.translation.x.isFinite,transform.translation.y.isFinite,transform.rotation.isFinite else { throw Failure.inconsistentEvidence }
            let solved = try RoomFeatureAlignment.solve(matches)
            guard solved.transform.translation.distance(to:transform.translation) < 1e-6,
                  abs(sin(solved.transform.rotation-transform.rotation)) < 1e-6,
                  cos(solved.transform.rotation-transform.rotation) > 0,
                  abs(solved.maximumResidual-maximumResidual) < 1e-6 else { throw Failure.inconsistentEvidence }
        }
    }
}
