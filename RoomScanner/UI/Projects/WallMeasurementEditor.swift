import SwiftUI

struct WallMeasurementEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var selected:UUID?
    @State private var thicknessText = ""
    @State private var lengthText = ""
    private var thickness: Double? {
        guard let value = ElementMeasurementEntry.metres(thicknessText, unit: .meters, locale: locale),
              (0.02..<2).contains(value) else { return nil }
        return value
    }
    private var clearLength: Double? {
        guard let value = ElementMeasurementEntry.metres(lengthText, unit: .meters, locale: locale),
              value > 0, value < 1000 else { return nil }
        return value
    }
    @State private var error:String?
    @State private var reviews:[SharedWallEstimator.Evaluation] = []
    @State private var thicknessConflicts:[WallThicknessReview.Issue] = []
    @State private var estimateBaseline:ProjectLayoutRevision.Floor?
    @State private var reviewTask:Task<Void,Never>?
    @State private var reviewing = false
    @Environment(\.locale) private var locale
    @AppStorage("measurementUnit") private var displayUnit:MeasurementUnit = .both
    @State private var correction:FieldLengthCorrection.Proposal?
    @State private var keepStart = true
    private var walls:[Wall] { LayoutWallInventory.items(floor.house).map(\.wall) }
    init(floor:Binding<ProjectLayoutRevision.Floor>,initialWallID:UUID? = nil) {
        _floor = floor;_selected = State(initialValue:initialWallID)
    }
    var body:some View {
        Form {
            Section("Field measurement") {
                Text("Measure across a doorway reveal. This records a finished-face thickness; it does not change captured clear room dimensions.").font(.caption)
                Picker("Wall",selection:$selected) {
                    Text("Choose wall").tag(Optional<UUID>.none)
                    ForEach(walls) { wall in Text(wallTitle(wall)).tag(Optional(wall.id)) }
                }
                TextField("Thickness in metres",text:$thicknessText)
                Button("Save verified thickness and lock") { save() }.disabled(selected == nil || thickness == nil)
            }
            Section("Clear wall length") {
                TextField("Field length in metres",text:$lengthText)
                Button("Save field length and lock wall") { saveLength() }.disabled(selected == nil || clearLength == nil)
                Text("Use the wall selected above. The field value is retained separately; locking prevents automatic endpoint repairs. A discrepancy needs review and does not silently rescale the room.").font(.caption)
                Toggle("Keep wall start fixed",isOn:$keepStart)
                Button("Preview measured-length correction") {
                    guard let selected else { return }
                    do { correction = try FieldLengthCorrection.propose(floor,wallID:selected,keepStart:keepStart) }
                    catch { self.error = "Correction needs a supported corner, unchanged locked neighbours, and valid opening hosts.";correction = nil }
                }.disabled(selected == nil)
                if let correction {
                    AdjustablePlanPreview(house:correction.adjusted.architecturalHouse,highlightedWallIDs:correction.movedWallIDs).frame(height:320)
                    Button("Apply measured-length correction to draft") {
                        guard floor == correction.original else { self.error = "The draft changed. Preview the correction again.";self.correction = nil;return }
                        floor = correction.adjusted;self.correction = nil
                    }
                }
                ForEach(floor.fieldWallLengths ?? []) { field in
                    VStack(alignment:.leading) {
                        Text(String(field.wallID.uuidString.prefix(8))+" · "+MeasurementFormat.length(field.metres,unit:displayUnit,locale:locale))
                        if let evidence = floor.elementDimensionOverrides?.first(where:{$0.quantity == .wallLength && $0.targets.contains(where:{$0.elementID == field.wallID})}) {
                            Text(AppLanguage.text(MeasurementEvidenceLabels.source(evidence.source),locale:locale)).font(.caption)
                            Text("Physical accuracy unknown · device validation pending").font(.caption).foregroundStyle(.secondary)
                        }
                        if field.locked { Label("Locked",systemImage:"lock").font(.caption) }
                        Button("Remove field length") {
                            floor.fieldWallLengths?.removeAll {$0.wallID == field.wallID}
                            floor.elementDimensionOverrides?.removeAll {$0.quantity == .wallLength && $0.targets.contains(where:{$0.elementID == field.wallID})}
                        }
                    }
                }
                ForEach(LayoutMeasurementResolution.lengthConflicts(floor)) { conflict in
                    Text("Geometry differs from field length by \(conflict.difference,format:.number.precision(.fractionLength(3))) m. Locked measurement retained.").font(.caption).foregroundStyle(DS.ColorToken.warning.color)
                }
            }
            Section("Estimates from registered rooms") {
                Button("Review shared-wall estimates") { reviewEstimates() }.disabled(reviewing)
                if reviewing { ProgressView() }
                Text("Requires two independently registered observations with a supporting corner. Single-sided walls and assumed placements cannot establish thickness.").font(.caption)
                ForEach(thicknessConflicts) { issue in
                    Text(WallThicknessReview.message(issue,locale:locale)).font(.caption).foregroundStyle(DS.ColorToken.warning.color)
                    NavigationLink("Preview field-thickness placement") { ThicknessPlacementReviewView(floor:$floor,wallIDs:Set(issue.sourceWallIDs)) }
                }
                if estimateBaseline != nil && reviews.isEmpty {
                    Text("No supported independent wall pair is available. Single-sided, changed or ambiguous registrations cannot establish thickness.").font(.caption)
                }
                ForEach(reviews.filter { review in selected.map { review.measurement.wallIDs.contains($0) } ?? true }) { review in
                    let estimate = review.measurement
                    VStack(alignment:.leading) {
                        if let reason = review.reason { Text(AppLanguage.text(reason.message,locale:locale)).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
                        if let value = estimate.thickness { Text("Estimated thickness: \(value,format:.number.precision(.fractionLength(3))) m") }
                        if let spread = estimate.spread { Text("Observation spread: \(spread,format:.number.precision(.fractionLength(3))) m").font(.caption) }
                        Text(AppLanguage.format("Usable samples: %@",[String(review.sampleCount)],locale:locale)).font(.caption)
                        if let mad = review.medianAbsoluteDeviation { Text(AppLanguage.format("Median absolute deviation: %@ m",[mad.formatted(.number.locale(locale).precision(.fractionLength(3)))],locale:locale)).font(.caption) }
                        Text(estimate.wallIDs.map { String($0.uuidString.prefix(8)) }.joined(separator:" · ")).font(.caption)
                        Button("Use estimate") {
                            guard floor == estimateBaseline else { self.error = AppLanguage.text("The draft changed. Review shared-wall estimates again.");return }
                            do { floor = try LayoutMeasurementResolution.merging(estimate,into:floor);reviews = [];estimateBaseline = nil }
                            catch { self.error = "This estimate conflicts with a locked field measurement. The locked value was retained." }
                        }.disabled(review.reason != nil)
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
            .onChange(of: selected) { _, _ in
                thicknessText = ""
                lengthText = ""
                correction = nil
            }
            .onChange(of: keepStart) { _, _ in correction = nil }
            .onDisappear { reviewTask?.cancel();reviewTask = nil }
            .alert("Measurement conflict",isPresented:Binding(get:{error != nil},set:{if !$0 {error = nil}})) { Button("OK") { error = nil } } message:{Text(error ?? "")}
    }
    private func reviewEstimates() {
        guard !reviewing else { return }
        reviewing = true;reviews = [];thicknessConflicts = [];estimateBaseline = nil
        let snapshot = floor
        reviewTask = Task {
            defer { reviewing = false }
            do {
                let result = try await BackgroundWork.run { (SharedWallEstimator.reviews(snapshot),WallThicknessReview.issues(snapshot)) }
                guard !Task.isCancelled else { return }
                guard floor == snapshot else { error = AppLanguage.text("The draft changed. Review shared-wall estimates again.");return }
                reviews = result.0;thicknessConflicts = result.1;estimateBaseline = snapshot
            } catch {
                if !Task.isCancelled { self.error = AppLanguage.text("Thickness review could not finish. Original measurements are unchanged.") }
            }
        }
    }
    private func wallTitle(_ wall:Wall) -> String {
        String(wall.id.uuidString.prefix(8))+" · "+String(format:"%.2f",wall.length)+" m"
    }
    private func saveLength() {
        guard let selected, let clearLength else { return }
        do {
            floor = try LayoutMeasurementResolution.recordingLength(.init(wallID: selected, metres: clearLength), in: floor)
            correction = nil
            lengthText = ""
        } catch {
            self.error = AppLanguage.text("Review or remove the existing wall length before changing it.", locale: locale)
        }
    }
    private func save() {
        guard let selected, let thickness else { return }
        let roomIDs = floor.house.allRooms.filter { $0.walls.contains { $0.id == selected } }.map(\.id)
        guard !roomIDs.isEmpty else { return }
        let value = SharedWallMeasurement(roomIDs:roomIDs,wallIDs:[selected],thickness:thickness,spread:nil,source:.manuallyVerified,locked:true)
        do {
            floor = try LayoutMeasurementResolution.merging(value,into:floor)
            thicknessText = ""
        }
        catch { self.error = AppLanguage.text("This value conflicts with a locked thickness. Review or remove the existing measurement before replacing it.") }
    }
}
