import Foundation
import simd

/// Review-only bridge from ORIGINAL captured surfaces. Never use a manually
/// placed/adjusted House as native-frame evidence. The builder is rerun here so
/// scene transforms, presets and stored drawing widths cannot create thickness.
enum NativeWallFaceReview {
    enum Failure:Error { case invalidInput }
    struct Capture {
        var id:UUID
        var house:House
        var sourceWallCount:Int
        var eligibleFaceCount:Int
        var evaluations:[SharedWallEstimator.Evaluation]
        var estimates:[SharedWallMeasurement] {
            evaluations.compactMap { $0.reason == nil ? $0.measurement : nil }
        }
    }
    /// Caller must supply the original shared-frame StructureBuilder snapshot,
    /// never concatenate independently placed ScanInputs to manufacture a frame.
    static func review(originalSharedFrame original:StructureInput) throws -> Capture {
        guard original.rooms.count <= 100,Set(original.rooms.map(\.id)).count == original.rooms.count,
              original.rooms.reduce(0,{$0+$1.walls.count}) <= 1000,
              original.rooms.reduce(0,{$0+$1.surfaces.count+$1.objects.count}) <= 10_000 else { throw Failure.invalidInput }
        func matrixFinite(_ matrix:simd_float4x4) -> Bool {
            [matrix.columns.0,matrix.columns.1,matrix.columns.2,matrix.columns.3].allSatisfy {
                [$0.x,$0.y,$0.z,$0.w].allSatisfy(\.isFinite)
            }
        }
        guard original.rooms.allSatisfy({ scan in
            scan.surfaces.allSatisfy { surface in
                matrixFinite(surface.transform) && [surface.dimensions.x,surface.dimensions.y,surface.dimensions.z].allSatisfy(\.isFinite) &&
                surface.polygonCorners.count <= 1000 && surface.polygonCorners.allSatisfy { [$0.x,$0.y,$0.z].allSatisfy(\.isFinite) }
            } && scan.objects.allSatisfy { object in
                matrixFinite(object.transform) && [object.dimensions.x,object.dimensions.y,object.dimensions.z].allSatisfy(\.isFinite)
            } && (scan.sections?.allSatisfy { [$0.center.x,$0.center.y,$0.center.z].allSatisfy(\.isFinite) } ?? true)
        }) else { throw Failure.invalidInput }
        let grouped = Dictionary(grouping:original.rooms.flatMap(\.walls),by:\.id)
        // Repeated native IDs are one observation, not independent wall faces.
        let unique = grouped.compactMapValues { $0.count == 1 ? $0.first : nil }
        let house = try HouseBuilder().build(from:original,name:"")
        guard house.allRooms.count <= 100 else { throw Failure.invalidInput }
        var faces:[(face:SharedWallEstimator.Face,source:ProjectReference?,story:Int)] = []
        for room in house.allRooms where room.floorOutlineSource != .boundsEstimate {
            guard room.transform == .identity,room.floorPolygon.count <= 1000,
                  Polygon2D.triangulation(room.floorPolygon).complete else { continue }
            for wall in room.walls where wall.confidence >= .medium {
                guard let native = unique[wall.id],let extent = verticalExtent(native) else { continue }
                let segment = wall.segment,normal = segment.leftNormal,mid = segment.midpoint
                let left = Polygon2D.contains(room.floorPolygon,mid+normal*0.05)
                let right = Polygon2D.contains(room.floorPolygon,mid-normal*0.05)
                guard left != right else { continue }
                faces.append((.init(roomID:room.id,wallID:wall.id,segment:segment,
                    inward:left ? normal : normal * -1,bottom:extent.lowerBound,top:extent.upperBound,
                    openings:room.openings.filter {$0.wallID == wall.id}.map(\.segment),
                    independentlyRegistered:false,registrationResidual:.infinity,originalCaptureID:original.id),nil,room.story))
            }
        }
        guard faces.count <= 1000 else { throw Failure.invalidInput }
        return .init(id:original.id,house:house,sourceWallCount:grouped.count,eligibleFaceCount:faces.count,
                     evaluations:SharedWallEstimator.evaluatePairs(faces,occupiedFloors:SharedWallEstimator.occupiedFloors(in:house)))
    }
    private static func verticalExtent(_ surface:ScanSurface) -> ClosedRange<Double>? {
        // Sloped/nonrectangular faces require per-position coverage, not an
        // axis-aligned height box. Leave them unresolved in this first adapter.
        guard surface.polygonCorners.isEmpty,surface.confidence >= .medium,
              surface.dimensions.x.isFinite,surface.dimensions.x > 0,
              surface.dimensions.y.isFinite,surface.dimensions.y > 0 else { return nil }
        let up = SIMD3(surface.transform.columns.1.x,surface.transform.columns.1.y,surface.transform.columns.1.z)
        let x = surface.transform.xAxis,z = SIMD3(surface.transform.columns.2.x,surface.transform.columns.2.y,surface.transform.columns.2.z)
        let center = surface.transform.translation
        guard [center.x,center.y,center.z,up.x,up.y,up.z,x.x,x.y,x.z,z.x,z.y,z.z].allSatisfy(\.isFinite),
              [x,up,z].allSatisfy({abs(simd_length($0)-1) < 0.001}),
              abs(simd_dot(x,up)) < 0.001,abs(simd_dot(x,z)) < 0.001,abs(simd_dot(up,z)) < 0.001,
              simd_dot(simd_cross(x,up),z) > 0.999,
              abs(up.y) >= cos(5 * Float.pi/180) else { return nil }
        let half = Double(surface.dimensions.y*abs(up.y))/2,y = Double(center.y)
        return (y-half)...(y+half)
    }
}
