import SwiftUI

struct ArchitecturalFeatureEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var candidates:[ArchitecturalFeature] = []
    @State private var suggested:ArchitecturalFeature?
    @State private var floorContact = false
    @Environment(\.locale) private var locale
    @State private var selected:UUID?
    @State private var bottom:Double?
    @State private var top:Double?
    @State private var spaceBelow = false
    @State private var kind = ArchitecturalFeature.Kind.unresolved
    private let kinds:[ArchitecturalFeature.Kind] = [.unresolved,.partition,.column,.shaft,.overheadBeam,.stairFlight,.landing ]
    var body:some View {
        Form {
            Section("Current architectural interpretation") {
                Plan2DView(house:floor.architecturalHouse,highlightedWallIDs:Set(suggested?.sourceElementIDs ?? []),architecturalFeatures:(floor.architecturalFeatures ?? [])+(suggested.map { [$0] } ?? [])).frame(height:300)
                Text("Net floor area: \(floor.areas.netFloorArea,format:.number.precision(.fractionLength(2))) m²").font(.caption)
                Text("Confirmed overhead features are removed from walking-height walls. Existing room divisions may still need a separate boundary correction.").font(.caption).foregroundStyle(.secondary)
            }
            if !candidates.isEmpty {
                Section("Possible pillars and beams") {
                    Text("Suggestions do not change walls or create rooms. Confirm the observed shape and vertical extent.").font(.caption)
                    ForEach(candidates) { candidate in
                        Button {
                            suggested = candidate;selected = nil;kind = candidate.kind
                            bottom = candidate.bottomAboveFloor;top = candidate.topAboveFloor;spaceBelow = false;floorContact = false
                        } label: {
                            VStack(alignment:.leading) {
                                Text(candidate.kind == .column ? "Possible pillar or shaft" : "Possible beam or bulkhead")
                                if let uncertainty = candidate.uncertainty { Text(AppLanguage.text(uncertainty,locale:locale)).font(.caption) }
                            }
                        }
                    }
                }
            }
            Section("Review projected feature") {
                Text("Choose a captured wall feature and classify it from field evidence. A short projection alone does not establish a beam or room.").font(.caption)
                Picker("Captured feature",selection:$selected) {
                    Text("Choose feature").tag(Optional<UUID>.none)
                    ForEach(LayoutWallInventory.items(floor.house).map(\.wall)) { wall in Text(String(wall.id.uuidString.prefix(8))).tag(Optional(wall.id)) }
                }
                Picker("Classification",selection:$kind) { ForEach(kinds,id:\.self) { Text(AppLanguage.text($0.titleKey,locale:locale)).tag($0) } }
                if kind == .overheadBeam || kind == .column {
                    TextField("Bottom above floor in metres",value:$bottom,format:.number)
                    TextField("Top above floor in metres",value:$top,format:.number)
                    if kind == .overheadBeam { Toggle("Continuous space below observed",isOn:$spaceBelow) }
                    else { Toggle("Pillar floor contact confirmed",isOn:$floorContact) }
                    if kind == .overheadBeam { Text("Confirm the vertical extent and open space beneath the beam. A short plan projection is insufficient.").font(.caption) }
                    else { Text("Confirm the full pillar footprint, floor contact and top height. Structural load-bearing status is not established by this scan.").font(.caption) }
                }
                Button("Confirm classification") { confirm() }.disabled((selected == nil && suggested == nil) || !validClassification)
            }
            Section("Reviewed features") {
                ForEach(floor.architecturalFeatures ?? []) { feature in
                    VStack(alignment:.leading) {
                        Text(AppLanguage.text(feature.kind.titleKey,locale:locale));Text(AppLanguage.text(feature.source.rawValue,locale:locale)).font(.caption).foregroundStyle(.secondary)
                        if let bottom = feature.bottomAboveFloor,let top = feature.topAboveFloor { Text("Vertical extent: \(bottom,format:.number.precision(.fractionLength(2)))–\(top,format:.number.precision(.fractionLength(2))) m").font(.caption) }
                        Button("Remove classification") { floor.architecturalFeatures?.removeAll { $0.id == feature.id } }
                    }
                }
            }
        }.navigationTitle("Architectural features")
            .task(id:floor) {
                let snapshot = floor
                candidates = [];suggested = nil
                if let values = try? await BackgroundWork.run({ ArchitecturalFeatureRecognition.candidates(snapshot) }),!Task.isCancelled,floor == snapshot { candidates = values }
            }
            .onChange(of:selected) { _,value in if value != nil { suggested = nil } }
    }
    private var validClassification:Bool {
        guard kind == .overheadBeam || kind == .column else { return true }
        guard let bottom,let top else { return false }
        return bottom.isFinite && top.isFinite && top > bottom && top < 100 && (kind == .overheadBeam ? bottom >= 1.8 && spaceBelow : (0...0.1).contains(bottom) && floorContact)
    }
    private func confirm() {
        guard validClassification else { return }
        if var candidate = suggested {
            candidate.kind = kind;candidate.source = .manuallyConfirmed;candidate.bottomAboveFloor = bottom;candidate.topAboveFloor = top;candidate.uncertainty = nil
            var values = floor.architecturalFeatures ?? [];values.removeAll { $0.id == candidate.id };values.append(candidate)
            floor.architecturalFeatures = values;suggested = nil;return
        }
        guard let selected,let room = floor.house.allRooms.first(where:{ $0.walls.contains { $0.id == selected } }),let wall = room.walls.first(where:{ $0.id == selected }) else { return }
        let a = room.transform.apply(wall.start),b = room.transform.apply(wall.end),n = Segment2D(start:a,end:b).leftNormal*(wall.thickness/2)
        var values = floor.architecturalFeatures ?? []
        values.removeAll { $0.sourceElementIDs.contains(selected) }
        values.append(.init(id:selected,kind:kind,source:.manuallyConfirmed,footprint:[a+n,b+n,b-n,a-n],bottomAboveFloor:[.overheadBeam,.column].contains(kind) ? bottom : nil,topAboveFloor:[.overheadBeam,.column].contains(kind) ? top : nil,sourceElementIDs:[selected],uncertainty:kind == .unresolved ? "Feature needs review" : nil))
        floor.architecturalFeatures = values
    }
}
