import SwiftUI

struct WallMeasurementEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var selected:UUID?
    @State private var thickness = 0.24
    @State private var clearLength = 1.0
    @State private var error:String?
    @State private var estimates:[SharedWallMeasurement] = []
    private var walls:[Wall] { LayoutWallInventory.items(floor.house).map(\.wall) }
    var body:some View {
        Form {
            Section("Field measurement") {
                Text("Measure across a doorway reveal. This records a finished-face thickness; it does not change captured clear room dimensions.").font(.caption)
                Picker("Wall",selection:$selected) {
                    Text("Choose wall").tag(Optional<UUID>.none)
                    ForEach(walls) { wall in Text(wallTitle(wall)).tag(Optional(wall.id)) }
                }
                TextField("Thickness in metres",value:$thickness,format:.number)
                Button("Save verified thickness and lock") { save() }.disabled(selected == nil || !thickness.isFinite || !(0.02...2).contains(thickness))
            }
            Section("Clear wall length") {
                TextField("Field length in metres",value:$clearLength,format:.number)
                Button("Save field length and lock wall") { saveLength() }.disabled(selected == nil || !clearLength.isFinite || clearLength <= 0 || clearLength >= 1000)
                Text("Use the wall selected above. The field value is retained separately; locking prevents automatic endpoint repairs. A discrepancy needs review and does not silently rescale the room.").font(.caption)
                ForEach(floor.fieldWallLengths ?? []) { field in
                    VStack(alignment:.leading) {
                        Text(String(field.wallID.uuidString.prefix(8))+" · "+String(format:"%.3f",field.metres)+" m")
                        if field.locked { Label("Locked",systemImage:"lock").font(.caption) }
                        Button("Remove field length") { floor.fieldWallLengths?.removeAll {$0.wallID == field.wallID} }
                    }
                }
                ForEach(LayoutMeasurementResolution.lengthConflicts(floor)) { conflict in
                    Text("Geometry differs from field length by \(conflict.difference,format:.number.precision(.fractionLength(3))) m. Locked measurement retained.").font(.caption).foregroundStyle(.orange)
                }
            }
            Section("Estimates from registered rooms") {
                Button("Review shared-wall estimates") { estimates = SharedWallEstimator.proposals(floor) }
                Text("Requires two independently registered observations with a supporting corner. Single-sided walls and assumed placements cannot establish thickness.").font(.caption)
                ForEach(Array(estimates.enumerated()),id:\.offset) { _,estimate in
                    VStack(alignment:.leading) {
                        if let value = estimate.thickness { Text("Estimated thickness: \(value,format:.number.precision(.fractionLength(3))) m") }
                        if let spread = estimate.spread { Text("Observation spread: \(spread,format:.number.precision(.fractionLength(3))) m").font(.caption) }
                        Text(estimate.wallIDs.map { String($0.uuidString.prefix(8)) }.joined(separator:" · ")).font(.caption)
                        Button("Use estimate") {
                            do { floor = try LayoutMeasurementResolution.merging(estimate,into:floor) }
                            catch { self.error = "This estimate conflicts with a locked field measurement. The locked value was retained." }
                        }
                    }
                }
            }
            Section("Measurement sources") {
                ForEach(Array((floor.wallMeasurements ?? []).enumerated()),id:\.offset) { index,value in
                    VStack(alignment:.leading) {
                        Text(value.source == .manuallyVerified ? "Manually verified" : value.source == .estimatedFromBothRooms ? "Estimated from both rooms" : value.source == .assumed ? "Assumed" : "Unknown")
                        if let thickness = value.thickness { Text("\(thickness,format:.number.precision(.fractionLength(3))) m") }
                        if value.locked { Label("Locked",systemImage:"lock") }
                        Button("Remove measurement",role:.destructive) { floor.wallMeasurements?.remove(at:index) }
                    }
                }
            }
        }.navigationTitle("Wall measurements")
            .alert("Measurement conflict",isPresented:Binding(get:{error != nil},set:{if !$0 {error = nil}})) { Button("OK") { error = nil } } message:{Text(error ?? "")}
    }
    private func wallTitle(_ wall:Wall) -> String {
        String(wall.id.uuidString.prefix(8))+" · "+String(format:"%.2f",wall.length)+" m"
    }
    private func saveLength() {
        guard let selected else { return }
        let field = FieldWallLength(wallID:selected,metres:clearLength)
        guard (try? field.validate()) != nil else { return }
        floor.fieldWallLengths = (floor.fieldWallLengths ?? []).filter {$0.wallID != selected}+[field]
    }
    private func save() {
        guard let selected else { return }
        let roomIDs = floor.house.allRooms.filter { $0.walls.contains { $0.id == selected } }.map(\.id)
        var values = floor.wallMeasurements ?? []
        values.removeAll { $0.wallIDs == [selected] }
        values.append(.init(roomIDs:roomIDs,wallIDs:[selected],thickness:thickness,spread:nil,source:.manuallyVerified,locked:true))
        floor.wallMeasurements = values
    }
}
