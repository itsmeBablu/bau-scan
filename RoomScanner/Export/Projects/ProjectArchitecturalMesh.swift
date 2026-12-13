import Foundation

/// Project-only geometry additions; legacy House capture/rendering is unchanged.
enum ProjectArchitecturalMesh {
    static func build(_ floor:ProjectLayoutRevision.Floor) -> TriangleMesh {
        let house = floor.architecturalHouse,features = floor.architecturalFeatures ?? []
        let base = PlanMeshBuilder().traceable(house,floorID:floor.id,floorName:floor.name)
        guard features.contains(where:{$0.source == .manuallyConfirmed && [.stairOpening,.overheadBeam,.column,.stairFlight,.landing].contains($0.kind)}) else { return base }
        var mesh = TriangleMesh();mesh.positions = base.positions;mesh.normals = base.normals
        for group in base.groups where !group.name.hasSuffix("/floor_slab") {
            mesh.group(group.name) { $0.triangles += base.triangles[group.triangles] }
        }
        let pieces = ArchitecturalFloorPieces.labelledPieces(house:house,features:features)
        let prefix = "floor_"+floor.id.uuidString+"_"+ArchivePath.component(floor.name)
        for room in house.allRooms {
            let roomPrefix = prefix+"/room_"+room.id.uuidString+"_"+ArchivePath.component(room.name)+"/"
            let roomPieces = pieces.filter { $0.roomID == room.id }
            // Group disjoint pieces by semantic identity. A level landing owns
            // its part of the slab once; ordinary floor pieces own the rest.
            let labels = Array(Set(roomPieces.compactMap(\.landingID))).sorted { $0.uuidString < $1.uuidString }
            for landingID in [Optional<UUID>.none]+labels.map(Optional.some) {
                let selected = roomPieces.filter { $0.landingID == landingID }
                guard !selected.isEmpty else { continue }
                mesh.group(roomPrefix+(landingID.map { "landing_"+$0.uuidString } ?? "floor_slab")) { target in
                    for piece in selected {
                        // Clipping at an existing corner can repeat that vertex.
                        // Remove numerical duplicates/collinear points only; do
                        // not simplify observed geometry at drawing tolerance.
                        let polygon = Polygon2D.simplified(piece.polygon,tolerance:1e-10)
                        PlanMeshBuilder.addSolid(.init(wallID:-1,footprint:polygon,bottom:-room.displayFloorSlabThickness,top:0),to:&target)
                    }
                }
            }
        }
        // Confirmed beam evidence has its real observed vertical interval. It
        // must not disappear merely because it was removed from walking walls.
        for beam in features where [.overheadBeam,.column].contains(beam.kind) && beam.source == .manuallyConfirmed {
            let exact = floor.observationHouse.allRooms.filter { room in room.walls.contains { beam.sourceElementIDs.contains($0.id) } }.sorted {$0.id.uuidString < $1.id.uuidString}
            let spatial = floor.observationHouse.allRooms.filter { room in RoomLabelPlacement.contained(Rect2D.bounding(beam.footprint),in:room.floorPolygon.map(room.transform.apply)) }
            guard let solid = ArchitecturalFeatureGeometry.beam(beam) ?? ArchitecturalFeatureGeometry.column(beam),
                  let owner = exact.first ?? (spatial.count == 1 ? spatial.first : nil),
                  house.allRooms.contains(where:{$0.id == owner.id}) else { continue }
            mesh.group(prefix+"/room_"+owner.id.uuidString+"_"+ArchivePath.component(owner.name)+(beam.kind == .column ? "/column_" : "/overhead_")+beam.id.uuidString) {
                PlanMeshBuilder.addSolid(.init(wallID:-1,footprint:solid.footprint,bottom:solid.bottom,top:solid.top),to:&$0)
            }
        }
        for flight in features where flight.kind == .stairFlight || (flight.kind == .landing && abs(flight.bottomAboveFloor ?? .infinity) >= 0.001) {
            guard let points = ObservedStairSurface.vertices(flight),let owner = house.allRooms.first(where:{ room in
                let center = flight.footprint.reduce(Point2D.zero,+)*(1/Double(flight.footprint.count))
                return Polygon2D.contains(room.floorPolygon.map(room.transform.apply),center)
            }) else { continue }
            let kind = flight.kind == .landing ? "landing_" : "stair_flight_"
            mesh.group(prefix+"/room_"+owner.id.uuidString+"_"+ArchivePath.component(owner.name)+"/"+kind+flight.id.uuidString) { target in
                let p = points.map { SIMD3<Float>(Float($0.x),Float($0.y),Float($0.z)) }
                target.addTriangle(p[0],p[1],p[2]);target.addTriangle(p[0],p[2],p[3])
            }
        }
        return mesh
    }
}
