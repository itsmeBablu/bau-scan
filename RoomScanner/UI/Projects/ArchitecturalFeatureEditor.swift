import SwiftUI

struct ArchitecturalFeatureEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var selected:UUID?
    @State private var bottom:Double?
    @State private var top:Double?
    @State private var spaceBelow = false
    @State private var kind = ArchitecturalFeature.Kind.unresolved
    private let kinds:[ArchitecturalFeature.Kind] = [.unresolved,.partition,.column,.shaft,.overheadBeam,.stairFlight,.landing ]
    var body:some View {
        Form {
            Section("Current architectural interpretation") {
                Plan2DView(house:floor.architecturalHouse).frame(height:300)
                Text("Net floor area: \(floor.areas.netFloorArea,format:.number.precision(.fractionLength(2))) m²").font(.caption)
                Text("Confirmed overhead features are removed from walking-height walls. Existing room divisions may still need a separate boundary correction.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Review projected feature") {
                Text("Choose a captured wall feature and classify it from field evidence. A short projection alone does not establish a beam or room.").font(.caption)
                Picker("Captured feature",selection:$selected) {
                    Text("Choose feature").tag(Optional<UUID>.none)
                    ForEach(LayoutWallInventory.items(floor.house).map(\.wall)) { wall in Text(String(wall.id.uuidString.prefix(8))).tag(Optional(wall.id)) }
                }
                Picker("Classification",selection:$kind) { ForEach(kinds,id:\.self) { Text($0.rawValue).tag($0) } }
                if kind == .overheadBeam {
                    TextField("Bottom above floor in metres",value:$bottom,format:.number)
                    TextField("Top above floor in metres",value:$top,format:.number)
                    Toggle("Continuous space below observed",isOn:$spaceBelow)
                    Text("Confirm the vertical extent and open space beneath the beam. A short plan projection is insufficient.").font(.caption)
                }
                Button("Confirm classification") { confirm() }.disabled(selected == nil || !validClassification)
            }
            Section("Reviewed features") {
                ForEach(floor.architecturalFeatures ?? []) { feature in
                    VStack(alignment:.leading) {
                        Text(feature.kind.rawValue);Text(feature.source.rawValue).font(.caption).foregroundStyle(.secondary)
                        if let bottom = feature.bottomAboveFloor,let top = feature.topAboveFloor { Text("Vertical extent: \(bottom,format:.number.precision(.fractionLength(2)))–\(top,format:.number.precision(.fractionLength(2))) m").font(.caption) }
                        Button("Remove classification") { floor.architecturalFeatures?.removeAll { $0.id == feature.id } }
                    }
                }
            }
        }.navigationTitle("Architectural features")
    }
    private var validClassification:Bool {
        guard kind == .overheadBeam else { return true }
        guard let bottom,let top else { return false }
        return bottom.isFinite && top.isFinite && bottom >= 1.8 && top > bottom && top < 100 && spaceBelow
    }
    private func confirm() {
        guard validClassification,let selected,let room = floor.house.allRooms.first(where:{ $0.walls.contains { $0.id == selected } }),let wall = room.walls.first(where:{ $0.id == selected }) else { return }
        let a = room.transform.apply(wall.start),b = room.transform.apply(wall.end),n = Segment2D(start:a,end:b).leftNormal*(wall.thickness/2)
        var values = floor.architecturalFeatures ?? []
        values.removeAll { $0.sourceElementIDs.contains(selected) }
        values.append(.init(id:selected,kind:kind,source:.manuallyConfirmed,footprint:[a+n,b+n,b-n,a-n],bottomAboveFloor:kind == .overheadBeam ? bottom : nil,topAboveFloor:kind == .overheadBeam ? top : nil,sourceElementIDs:[selected],uncertainty:kind == .unresolved ? "Feature needs review" : nil))
        floor.architecturalFeatures = values
    }
}
