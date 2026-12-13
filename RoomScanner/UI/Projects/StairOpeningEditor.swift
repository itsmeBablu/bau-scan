import SwiftUI

struct StairOpeningEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var points:[Point2D] = [.zero,.init(x:1,y:0),.init(x:1,y:2),.init(x:0,y:2)]
    @State private var error:String?
    @State private var kind = ArchitecturalFeature.Kind.stairOpening
    @State private var lowerHeight = 0.0
    @State private var upperHeight = 3.0
    private var valid:Bool { points.allSatisfy { $0.x.isFinite && $0.y.isFinite } && Polygon2D.area(points) > 0.01 && Polygon2D.triangulation(points).complete }
    var body:some View {
        Form {
            Section {
                Picker("Stair feature",selection:$kind) {
                    Text("Stair opening").tag(ArchitecturalFeature.Kind.stairOpening)
                    Text("Stair flight envelope").tag(ArchitecturalFeature.Kind.stairFlight)
                    Text("Landing surface").tag(ArchitecturalFeature.Kind.landing)
                }
                Text("Enter the observed stairwell opening boundary in the floor plan frame, in metres. Include only the void; retain the walkable landing outside it.").font(.caption)
                if kind != .stairOpening {
                    Text("For a flight, enter four corners: first the two lower-edge corners, then the two upper-edge corners around the boundary. Enter observed endpoint heights; individual treads are not inferred.").font(.caption)
                    TextField("Lower height above floor in metres",value:$lowerHeight,format:.number)
                    if kind == .stairFlight { TextField("Upper height above floor in metres",value:$upperHeight,format:.number) }
                }
            }
            ForEach(points.indices,id:\.self) { i in
                Section("Boundary corner \(i+1)") {
                    TextField("Plan X",value:$points[i].x,format:.number)
                    TextField("Plan Y",value:$points[i].y,format:.number)
                }
            }
            Section {
                Button("Add boundary corner") { if points.count < 20 { points.append(points.last ?? .zero) } }
                Button("Remove last corner") { if points.count > 3 { points.removeLast() } }
                if valid {
                    Text("Opening area: \(Polygon2D.area(points),format:.number.precision(.fractionLength(2))) m²")
                    Button("Confirm stair feature") { save() }
                }
                if let error { Text(error) }
            }
            Section("Confirmed openings") {
                ForEach((floor.architecturalFeatures ?? []).filter { [.stairOpening,.stairFlight,.landing].contains($0.kind) }) { feature in
                    VStack(alignment:.leading) {
                        Text(feature.kind.rawValue)
                        Text("\(Polygon2D.area(feature.footprint),format:.number.precision(.fractionLength(2))) m²")
                        Button("Remove opening",role:.destructive) { floor.architecturalFeatures?.removeAll { $0.id == feature.id } }
                    }
                }
            }
        }.navigationTitle("Stairwell openings")
    }
    private func save() {
        guard valid else { return }
        let polygons = floor.house.allRooms.map { room in room.floorPolygon.map(room.transform.apply) }
        guard points.allSatisfy({ point in polygons.contains { polygon in Polygon2D.contains(polygon,point) || polygon.indices.contains { i in Segment2D(start:polygon[i],end:polygon[(i+1)%polygon.count]).distance(to:point) < 0.02 } } }) else { error = "The opening must lie within the observed floor boundary.";return }
        var values = floor.architecturalFeatures ?? []
        guard !values.contains(where:{ $0.kind == kind && $0.footprint == points }) else { return }
        let feature = ArchitecturalFeature(id:UUID(),kind:kind,source:.manuallyConfirmed,footprint:points,bottomAboveFloor:kind == .stairOpening ? nil : lowerHeight,topAboveFloor:kind == .stairOpening ? nil : kind == .landing ? lowerHeight : upperHeight,sourceElementIDs:[])
        if kind != .stairOpening,ObservedStairSurface.vertices(feature) == nil { error = "Enter a planar four-corner surface with valid observed heights.";return }
        values.append(feature)
        floor.architecturalFeatures = values;error = nil
    }
}
