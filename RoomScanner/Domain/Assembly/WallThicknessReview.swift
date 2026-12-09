import Foundation

/// A field lock wins numerically but cannot establish agreement with the
/// captured faces. Report disagreement without moving either clear room face.
enum WallThicknessReview {
    struct Settings { var disagreementTolerance = 0.01 }
    struct Issue:Identifiable,Equatable {
        var sourceWallIDs:[UUID]
        var resolvedThickness:Double
        var observedFaceGap:Double
        var id:String { sourceWallIDs.map(\.uuidString).joined(separator:"/") }
    }
    static func issues(_ floor:ProjectLayoutRevision.Floor,settings:Settings = .init()) -> [Issue] {
        let house = floor.architecturalHouse
        guard settings.disagreementTolerance.isFinite,settings.disagreementTolerance > 0,
              house.allRooms.count <= 100,house.allRooms.reduce(0,{$0+$1.walls.count}) <= 1000 else { return [] }
        let graph = HouseWallGraph(house:house)
        var result:[Issue] = []
        for wall in graph.walls where wall.wallType == .interior && wall.thicknessSource == .entered {
            let observations = house.allRooms.flatMap { room in
                room.walls.filter { wall.sourceWallIds.contains($0.id) }.map { source in
                    (room.id,Segment2D(start:room.transform.apply(source.start),end:room.transform.apply(source.end)))
                }
            }
            guard observations.count == 2,observations[0].0 != observations[1].0 else { continue }
            let a = observations[0].1,b = observations[1].1
            guard abs(cos(a.angle-b.angle)) >= cos(3 * .pi/180) else { continue }
            let delta = b.midpoint-a.midpoint
            let gap = abs(delta.x*a.leftNormal.x+delta.y*a.leftNormal.y)
            guard gap.isFinite,gap >= 0.01,abs(gap-wall.thickness) > settings.disagreementTolerance else { continue }
            result.append(.init(sourceWallIDs:wall.sourceWallIds.sorted { $0.uuidString < $1.uuidString },resolvedThickness:wall.thickness,observedFaceGap:gap))
        }
        // A long wall may have multiple resolved overlap sections. One source
        // pair should produce one warning, not one repeated line per section.
        var seen = Set<String>()
        return result.sorted { $0.id < $1.id }.filter { seen.insert($0.id).inserted }
    }
    static func message(_ issue:Issue,locale:Locale) -> String {
        let format: (Double)->String = { $0.formatted(.number.locale(locale).precision(.fractionLength(3))) }
        return AppLanguage.format("Entered thickness %@ m differs from observed face gap %@ m. Review alignment or the field value; captured clear dimensions are unchanged.",[format(issue.resolvedThickness),format(issue.observedFaceGap)],locale:locale)
    }
}
