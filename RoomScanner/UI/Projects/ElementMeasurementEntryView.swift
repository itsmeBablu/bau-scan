import SwiftUI

enum MeasurementEvidenceLabels {
    static func quantity(_ value:ElementMeasurement.Quantity) -> String {
        switch value {
        case .wallLength:return "Wall length"
        case .openingWidth:return "Opening width"
        case .openingHeight:return "Opening height"
        case .sillHeight:return "Opening sill height"
        case .clearCeilingHeight:return "Clear ceiling height"
        }
    }
    static func source(_ value:ElementMeasurement.Source) -> String {
        switch value { case .laser:return "Laser measurement";case .manual:return "Manual entry";case .tap:return "Tap measurement" }
    }
}

/// Durable evidence entry only. Acceptance and geometry changes are separate.
struct ElementMeasurementEntryView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    let context:ElementCheckReviewView.Context
    let roomID:UUID
    let allowsApplying:Bool
    @State private var quantity:ElementMeasurement.Quantity
    @State private var selected:UUID?
    @State private var source = ElementMeasurement.Source.manual
    @State private var unit = MeasurementUnit.meters
    @State private var entered = ""
    @State private var inches = ""
    @State private var values:[Double] = []
    @State private var heightConfirmed = false
    @State private var document:ElementMeasurement.Document?
    @State private var busy = false
    @State private var loading = true
    @State private var error:String?
    @State private var reload = UUID()
    @State private var worker:Task<Void,Never>?
    @Environment(\.locale) private var locale
    @AppStorage("measurementUnit") private var displayUnit:MeasurementUnit = .both
    init(floor:Binding<ProjectLayoutRevision.Floor>,context:ElementCheckReviewView.Context,roomID:UUID,initialElementID:UUID? = nil,initialQuantity:ElementMeasurement.Quantity? = nil,allowsApplying:Bool = true) {
        _floor = floor;self.context = context;self.roomID = roomID;self.allowsApplying = allowsApplying
        let room = floor.wrappedValue.observationHouse.allRooms.first(where:{$0.id == roomID})
        let target = ElementMeasurementEntry.target(room:room,elementID:initialElementID,quantity:initialQuantity)
        _quantity = State(initialValue:target.quantity)
        _selected = State(initialValue:target.elementID)
    }
    private var room:FloorPlan? { floor.observationHouse.allRooms.first(where:{$0.id == roomID}) }
    private var input:Double? { ElementMeasurementEntry.metres(entered,inches:inches,unit:unit,locale:locale) }
    private var ready:Bool {
        guard let input else { return false }
        return (quantity == .sillHeight || input > 0) && values.count < 20 && (quantity == .clearCeilingHeight ? heightConfirmed : selected != nil)
    }
    var body:some View {
        Form {
            Section {
                Text("Recording evidence does not change geometry or replace a locked value. Physical accuracy remains unknown.").font(.caption)
                if let room { Text(room.name) }
                else { Text("The saved room is unavailable. Reopen element review.") }
            }
            if let room {
                targetSection(room)
                inputSection
                Section("Retained repeats") {
                    ForEach(Array(values.enumerated()),id:\.offset) { i,value in
                        HStack {
                            Text(MeasurementFormat.length(value,unit:displayUnit,locale:locale))
                            Spacer()
                            Button("Remove",role:.destructive) { values.remove(at:i) }
                        }
                    }
                    Text("Up to 20 repeats are retained. The saved value is their median; repeat spread is not accuracy.").font(.caption)
                    Button("Save measurement evidence") { worker = Task { await save() } }
                        .disabled(document == nil || values.isEmpty || (quantity == .clearCeilingHeight ? !heightConfirmed : selected == nil))
                }
            }
            if busy { ProgressView() }
            if let error { Text(AppLanguage.text(error,locale:locale)).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
            Button("Reload measurement evidence") { reload = UUID() }
            if let document {
                Section("Saved measurement evidence") {
                    ForEach(document.observations.filter {$0.roomID == roomID}) { observation in
                        MeasurementEvidenceRow(observation:observation,document:document,floor:floor,unit:displayUnit)
                        if allowsApplying,ElementDimensionOverride.canApply(observation,in:document,to:floor),floor.elementDimensionOverrides?.contains(where:{$0.observationID == observation.id && $0.matchesCurrentGeometry(floor)}) != true,ElementMeasurement.mapping(observation,in:document,to:floor) == .exactSavedID {
                            NavigationLink("Preview measurement correction") { ElementDimensionCorrectionView(floor:$floor,context:context,observationID:observation.id) }
                        }
                    }
                }
            }
        }.disabled(busy || loading).navigationTitle("Record measurement evidence")
            .task(id:reload) {
                let token = reload
                loading = true;defer { if reload == token { loading = false } }
                do {
                    let value = try await BackgroundWork.run { try ElementMeasurementStore.read(root:context.root,projectID:context.projectID) }
                    guard !Task.isCancelled,reload == token else { return }
                    if document == nil { unit = displayUnit == .both ? .meters : displayUnit }
                    document = value;error = nil
                } catch { if !Task.isCancelled { self.error = "Measurement evidence could not be loaded. Existing data was retained." } }
            }
            .onChange(of:floor) { _,_ in values = [];entered = "";inches = "";heightConfirmed = false }
            .onChange(of:quantity) { _,_ in values = [];selected = nil;heightConfirmed = false }
            .onChange(of:selected) { _,_ in values = [] }
            .onChange(of:source) { _,_ in values = [] }
            .onChange(of:unit) { _,_ in entered = "";inches = "" }
            .onDisappear { worker?.cancel();worker = nil }
    }
    private func targetSection(_ room:FloorPlan) -> some View {
        Section("Measured target") {
            Picker("Quantity",selection:$quantity) {
                ForEach(ElementMeasurement.Quantity.allCases,id:\.self) { Text(AppLanguage.text(MeasurementEvidenceLabels.quantity($0),locale:locale)).tag($0) }
            }
            if quantity == .wallLength {
                Picker("Wall",selection:$selected) {
                    Text("Choose wall").tag(Optional<UUID>.none)
                    ForEach(room.walls) { wall in Text(String(wall.id.uuidString.prefix(8))+" · "+MeasurementFormat.length(wall.length,unit:displayUnit,locale:locale)).tag(Optional(wall.id)) }
                }
            } else if quantity != .clearCeilingHeight {
                Picker("Opening",selection:$selected) {
                    Text("Choose opening").tag(Optional<UUID>.none)
                    ForEach(room.openings) { opening in Text(String(opening.id.uuidString.prefix(8))).tag(Optional(opening.id)) }
                }
            } else {
                Text("A wall-height surrogate is not clear ceiling height. Enter only a separately measured floor-to-ceiling value.").font(.caption)
                Toggle("I measured the clear floor-to-ceiling height",isOn:$heightConfirmed)
            }
        }
    }
    private var inputSection:some View {
        Section("New reading") {
            Picker("Measurement source",selection:$source) {
                ForEach([ElementMeasurement.Source.manual,.laser],id:\.self) { Text(AppLanguage.text(MeasurementEvidenceLabels.source($0),locale:locale)).tag($0) }
            }
            Picker("Input unit",selection:$unit) {
                ForEach(MeasurementUnit.allCases.filter {$0 != .both}) { Text(AppLanguage.text($0.titleKey,locale:locale)).tag($0) }
            }
            Text("Enter decimal values without thousands separators.").font(.caption)
            if unit == .feetAndInches {
                Text("Use whole feet and inches below 12.").font(.caption)
                TextField("Feet",text:$entered)
                TextField("Inches",text:$inches)
            } else {
                Text(unit.shortLabel).font(.caption)
                TextField("Measured value",text:$entered)
            }
            Button("Add repeat") { if let input { values.append(input);entered = "";inches = "" } }.disabled(!ready)
        }
    }
    @MainActor private func save() async {
        guard !busy,!loading,let document else { return }
        busy = true;defer { busy = false }
        let baseline = floor
        do {
            let (snapshot,observation) = try ElementMeasurementEntry.make(document:document,floor:baseline,roomID:roomID,elementID:selected,quantity:quantity,source:source,values:values)
            let saved = try await BackgroundWork.run {
                try ElementMeasurementStore.append(root:context.root,projectID:context.projectID,expectedRevision:document.revision,floor:baseline,snapshots:[snapshot],observations:[observation])
            }
            guard !Task.isCancelled else { return }
            self.document = saved;values = []
            error = floor == baseline ? nil : "The layout changed. Evidence is retained as historical; review it before applying."
        } catch { if !Task.isCancelled { self.error = "Measurement could not be saved. Reload evidence and check the target. Existing data was retained." } }
    }
}

private struct MeasurementEvidenceRow:View {
    let observation:ElementMeasurement.Observation
    let document:ElementMeasurement.Document
    let floor:ProjectLayoutRevision.Floor
    let unit:MeasurementUnit
    @Environment(\.locale) private var locale
    var body:some View {
        VStack(alignment:.leading) {
            if let snapshot = document.snapshots.first(where:{$0.id == observation.snapshotID}) { Text(snapshot.room.name) }
            Text(AppLanguage.text(MeasurementEvidenceLabels.quantity(observation.quantity),locale:locale)).font(.headline)
            Text(MeasurementFormat.length(observation.metres,unit:unit,locale:locale))
            Text(AppLanguage.text(MeasurementEvidenceLabels.source(observation.source),locale:locale)).font(.caption)
            Text(observation.createdAt,format:.dateTime).font(.caption)
            if floor.elementDimensionOverrides?.contains(where:{$0.observationID == observation.id && $0.matchesCurrentGeometry(floor)}) == true {
                Text("Applied to this layout; acceptance and Undo use the layout revision history.").font(.caption)
            } else if let snapshot = document.snapshots.first(where:{$0.id == observation.snapshotID}),snapshot.floorID != floor.id {
                Text("Evidence from another saved floor; review in that layout.").font(.caption)
                Text(String(snapshot.floorID.uuidString.prefix(8))).font(.caption)
            } else {
                Text(ElementMeasurement.mapping(observation,in:document,to:floor) == .exactSavedID ? "Exact saved snapshot; not applied to geometry" : "Historical or unbound evidence; not applied to geometry").font(.caption)
            }
            ForEach(Array(observation.repeats.enumerated()),id:\.offset) { _,value in
                Text(MeasurementFormat.length(value.metres,unit:unit,locale:locale)).font(.caption)
            }
            if let spread = observation.repeatSpread { Text(AppLanguage.text("Repeat spread",locale:locale)+": "+MeasurementFormat.length(spread,unit:unit,locale:locale)).font(.caption) }
            if let reason = observation.unresolvedReason { Text(AppLanguage.text(reason,locale:locale)).font(.caption) }
            Text("Physical accuracy unknown · device validation pending").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct ElementMeasurementHistoryView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    let context:ElementCheckReviewView.Context
    var allowsApplying = true
    @State private var document:ElementMeasurement.Document?
    @State private var failed = false
    @State private var reload = UUID()
    @AppStorage("measurementUnit") private var unit:MeasurementUnit = .both
    var body:some View {
        List {
            if let document {
                ForEach(document.observations) { observation in
                    MeasurementEvidenceRow(observation:observation,document:document,floor:floor,unit:unit)
                    if allowsApplying,ElementDimensionOverride.canApply(observation,in:document,to:floor),floor.elementDimensionOverrides?.contains(where:{$0.observationID == observation.id && $0.matchesCurrentGeometry(floor)}) != true,ElementMeasurement.mapping(observation,in:document,to:floor) == .exactSavedID {
                        NavigationLink("Preview measurement correction") { ElementDimensionCorrectionView(floor:$floor,context:context,observationID:observation.id) }
                    }
                }
                if document.observations.isEmpty { Text("No measurement evidence saved yet.") }
            } else if failed { Text("Measurement evidence could not be loaded. Existing data was retained.") }
            else { ProgressView() }
            Button("Reload measurement evidence") { reload = UUID() }
        }.navigationTitle("Saved measurement evidence")
            .task(id:reload) {
                do {
                    let value = try await BackgroundWork.run { try ElementMeasurementStore.read(root:context.root,projectID:context.projectID) }
                    guard !Task.isCancelled else { return };document = value;failed = false
                } catch { if !Task.isCancelled { failed = true } }
            }
    }
}


struct ElementMeasurementRoomListView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    let context:ElementCheckReviewView.Context
    var allowsApplying = true
    var body:some View {
        List(floor.observationHouse.allRooms) { room in
            NavigationLink(room.name) { ElementMeasurementEntryView(floor:$floor,context:context,roomID:room.id,allowsApplying:allowsApplying) }
        }.navigationTitle("Record measurement evidence")
    }
}
