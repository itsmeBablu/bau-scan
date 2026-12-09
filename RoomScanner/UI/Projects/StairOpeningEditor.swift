import SwiftUI

struct StairOpeningEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var points:[Point2D] = [.zero,.init(x:1,y:0),.init(x:1,y:2),.init(x:0,y:2)]
    @State private var error:String?
    private var valid:Bool { points.allSatisfy { $0.x.isFinite && $0.y.isFinite } && Polygon2D.area(points) > 0.01 && Polygon2D.triangulation(points).complete }
    var body:some View {
        Form {
            Section {
                Text("Enter the observed stairwell opening boundary in the floor plan frame, in metres. Include only the void; retain the walkable landing outside it.").font(.caption)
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
                    Button("Confirm stair opening") { save() }
                }
                if let error { Text(error) }
            }
            Section("Confirmed openings") {
                ForEach((floor.architecturalFeatures ?? []).filter { $0.kind == .stairOpening }) { feature in
                    VStack(alignment:.leading) {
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
        guard !values.contains(where:{ $0.kind == .stairOpening && $0.footprint == points }) else { return }
        values.append(.init(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:points,sourceElementIDs:[]))
        floor.architecturalFeatures = values;error = nil
    }
}
