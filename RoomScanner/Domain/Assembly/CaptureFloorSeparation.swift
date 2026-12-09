import Foundation

/// Derived project proposals from a continuous raw scan with multiple observed
/// horizontal floor polygons. Never change the original House/ScanInput package.
enum CaptureFloorSeparation {
    struct Evidence:Codable,Equatable {
        var sourceCaptureID:UUID
        var unassignedElementIDs:[UUID]
        var method = "observedHorizontalFloorPolygonsAndWallBottoms"
        var accuracyMm:Double? = nil
    }
    struct Result { var house:House?;var unresolved:[UUID] }
    static func propose(_ scan:ScanInput,name:String) -> Result {
        guard scan.surfaces.count <= 10_000,scan.objects.count <= 2000,scan.floors.count <= 200,
              Set(scan.surfaces.map(\.id)).count == scan.surfaces.count,
              Set(scan.objects.map(\.id)).count == scan.objects.count else { return .init(house:nil,unresolved:[]) }
        struct Floor { var surface:ScanSurface;var elevation:Double;var polygon:[Point2D] }
        var candidates:[Floor] = []
        for surface in scan.floors where surface.confidence >= .medium && surface.polygonCorners.count >= 3 && surface.polygonCorners.count <= 1000 {
            let points = surface.polygonCorners.map { p -> TechnicalPoint3 in
                let t = surface.transform
                func coordinate(_ row:Int) -> Double { Double(t[0][row]*p.x+t[1][row]*p.y+t[2][row]*p.z+t[3][row]) }
                return .init(x:coordinate(0),y:coordinate(1),z:coordinate(2))
            }
            guard points.allSatisfy({[$0.x,$0.y,$0.z].allSatisfy(\.isFinite)}) else { continue }
            let elevations = points.map { Double($0.y) }
            guard let low = elevations.min(),let high = elevations.max(),high-low <= 0.05 else { continue }
            let polygon = points.map { Point2D(x:Double($0.x),y:Double(-$0.z)) }
            guard Polygon2D.area(polygon) >= 1,Polygon2D.triangulation(polygon).complete else { continue }
            candidates.append(.init(surface:surface,elevation:(low+high)/2,polygon:polygon))
        }
        candidates.sort { $0.elevation == $1.elevation ? $0.surface.id.uuidString < $1.surface.id.uuidString : $0.elevation < $1.elevation }
        var groups:[[Floor]] = []
        for candidate in candidates {
            if let last = groups.indices.last,let first = groups[last].first,candidate.elevation-first.elevation <= 0.2 { groups[last].append(candidate) }
            else { groups.append([candidate]) }
        }
        guard groups.count >= 2,groups.count <= 20 else { return .init(house:nil,unresolved:[]) }
        let datums = groups.map { group in group.map(\.elevation).sorted()[group.count/2] }
        // Avoid declaring staircase steps or small level changes to be storeys.
        guard zip(datums,datums.dropFirst()).allSatisfy({$0.1-$0.0 >= 1.8}) else { return .init(house:nil,unresolved:scan.floors.map(\.id)) }
        func floorIndex(bottom:Double) -> Int? {
            let possible = datums.indices.filter { abs(datums[$0]-bottom) <= 0.2 }
            return possible.count == 1 ? possible.first : nil
        }
        var walls:[Int:[ScanSurface]] = [:],wallFloor:[UUID:Int] = [:],unresolved = Set<UUID>()
        for wall in scan.walls {
            let bottom = Double(wall.transform.translation.y-wall.dimensions.y/2)
            guard wall.confidence >= .medium,let index = floorIndex(bottom:bottom),wall.dimensions.y > 0 else { unresolved.insert(wall.id);continue }
            // A tall shaft/stair wall can span storeys. Do not copy its complete
            // height into both floors or crop original evidence by assumption.
            if index+1 < datums.count,Double(wall.transform.translation.y+wall.dimensions.y/2) > datums[index+1]+0.2 { unresolved.insert(wall.id);continue }
            walls[index,default:[]].append(wall);wallFloor[wall.id] = index
        }
        guard datums.indices.allSatisfy({(walls[$0]?.count ?? 0) >= 3}) else { return .init(house:nil,unresolved:Array(unresolved).sorted{$0.uuidString < $1.uuidString}) }
        var rooms:[Int:[FloorPlan]] = [:]
        for index in datums.indices {
            var surfaces = (walls[index] ?? [])+groups[index].map(\.surface)
            for opening in scan.openings {
                if let host = opening.parentID,wallFloor[host] == index { surfaces.append(opening) }
                else if opening.parentID == nil {
                    // An unhosted window's sill is unknown; only openings whose
                    // bottom independently identifies a floor can be assigned.
                    let bottom = Double(opening.transform.translation.y-opening.dimensions.y/2)
                    if floorIndex(bottom:bottom) == index { surfaces.append(opening) }
                }
            }
            let objects = scan.objects.filter { floorIndex(bottom:Double($0.transform.translation.y-$0.dimensions.y/2)) == index }
            var local = ScanInput(id:ArchitecturalEdgeCoverage.identity(surface:scan.id,index:index+100_000),story:index,sectionLabels:[],surfaces:surfaces,objects:objects)
            local.sections = scan.sections?.filter { section in
                let height = Double(section.center.y)
                return height >= datums[index]-0.2 && (index+1 == datums.count || height < datums[index+1]-0.2)
            }
            local.sectionLabels = local.sections?.map(\.label) ?? []
            var builder = FloorPlanBuilder();builder.alignToLongestWall = false
            let plan = builder.build(from:local,name:RoomNaming().proposedName(for:local.sectionLabels,existingNames:[]))
            guard plan.floorOutlineSource == .capturedSurface else { return .init(house:nil,unresolved:scan.floors.map(\.id)) }
            var regions = RoomRegionBuilder.rooms(from:plan,scan:local)
            for i in regions.indices { regions[i].story = index;regions[i].sourceCaptureID = scan.id }
            rooms[index] = regions
        }
        let assigned = Set(walls.values.flatMap{$0}.map(\.id)+groups.flatMap{$0}.map{$0.surface.id})
        let assignedOpenings = Set(rooms.values.flatMap{$0}.flatMap{$0.openings}.map(\.id))
        let assignedObjects = Set(rooms.values.flatMap{$0}.flatMap{$0.objects}.map(\.id))
        unresolved.formUnion(scan.surfaces.filter { !assigned.contains($0.id) && !assignedOpenings.contains($0.id) }.map(\.id))
        unresolved.formUnion(scan.objects.filter { !assignedObjects.contains($0.id) }.map(\.id))
        let stories = datums.indices.map { Story(index:$0,rooms:rooms[$0] ?? [],floorElevation:datums[$0]) }
        return .init(house:House(id:scan.id,name:name,stories:stories),unresolved:Array(unresolved).sorted{$0.uuidString < $1.uuidString})
    }
}
