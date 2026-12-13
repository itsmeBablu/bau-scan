import SwiftUI

struct ElementDimensionCorrectionView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    let context:ElementCheckReviewView.Context
    let observationID:UUID
    @State private var document:ElementMeasurement.Document?
    @State private var proposal:ElementDimensionOverride.Proposal?
    @State private var replaceLocked = false
    @State private var needsReplacement = false
    @State private var keepWallStart = true
    @State private var busy = false
    @State private var message:String?
    @State private var worker:Task<Void,Never>?
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @AppStorage("measurementUnit") private var unit:MeasurementUnit = .both
    private var observation:ElementMeasurement.Observation? { document?.observations.first(where:{$0.id == observationID}) }
    var body:some View {
        Form {
            if let observation {
                Section("Measurement evidence") {
                    Text(AppLanguage.text(MeasurementEvidenceLabels.quantity(observation.quantity),locale:locale))
                    Text(MeasurementFormat.length(observation.metres,unit:unit,locale:locale))
                    Text(AppLanguage.text(MeasurementEvidenceLabels.source(observation.source),locale:locale))
                    Text("Original scans and measurement evidence remain unchanged. This preview changes only a layout draft.").font(.caption)
                    Text("Physical accuracy unknown · device validation pending").font(.caption)
                    if observation.source == .tap { Text("This tap value uses explicitly matched saved corners and retained camera hits. It has not been checked against a laser.").font(.caption) }
                    if observation.quantity == .clearCeilingHeight {
                        Text("Changing clear height requires aligned observations of a flat floor and ceiling with a closed room boundary. Otherwise the value remains measurement evidence.").font(.caption)
                    }
                }
                if observation.quantity == .wallLength { Toggle("Keep wall start fixed",isOn:$keepWallStart) }
                if needsReplacement {
                    Toggle("Replace conflicting locked value",isOn:$replaceLocked)
                    Text("Replacement requires a new preview and Apply. Earlier values remain in layout history.").font(.caption)
                }
                Button("Preview measurement correction") { worker = Task { await preview() } }.disabled(busy || document == nil)
                if let proposal {
                    Section("Dimension changes") {
                        ForEach(Array(proposal.affected).sorted {$0.roomID.uuidString < $1.roomID.uuidString},id:\.self) { target in
                            VStack(alignment:.leading) {
                                if let room = proposal.original.house.allRooms.first(where:{$0.id == target.roomID}) { Text(room.name) }
                                if let before = ElementDimensionOverride.Record.value(target,quantity:observation.quantity,in:proposal.original) {
                                    Text(MeasurementFormat.length(before,unit:unit,locale:locale)+" → "+MeasurementFormat.length(observation.metres,unit:unit,locale:locale)).monospacedDigit()
                                } else { Text("Original height varies; review the room measurements.").font(.caption) }
                            }
                        }
                    }
                    Section("Original") { AdjustablePlanPreview(house:proposal.original.architecturalHouse).frame(height:250) }
                    Section("Adjusted") { AdjustablePlanPreview(house:proposal.adjusted.architecturalHouse).frame(height:250) }
                    Text("Shared opening observations are included when their host and position correspond. No opening category or swing is changed.").font(.caption)
                    Button("Apply measurement correction to draft") {
                        guard floor == proposal.original else { message = "The draft changed. Preview the correction again.";self.proposal = nil;return }
                        floor = proposal.adjusted;dismiss()
                    }.disabled(busy)
                    Text("Accept the layout to retain this revision. Undo restores the previous layout; measurement history is retained.").font(.caption)
                }
            } else { ProgressView() }
            if busy { ProgressView() }
            if let message { Text(AppLanguage.text(message,locale:locale)).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
        }.navigationTitle("Measurement correction")
            .task {
                do {
                    let value = try await BackgroundWork.run { try ElementMeasurementStore.read(root:context.root,projectID:context.projectID) }
                    guard !Task.isCancelled else { return };document = value
                    if observation == nil { message = "Measurement evidence is unavailable. Reopen review." }
                } catch { if !Task.isCancelled { message = "Measurement evidence could not be loaded. Existing data was retained." } }
            }
            .onChange(of:floor) { _,_ in proposal = nil }
            .onChange(of:replaceLocked) { _,_ in proposal = nil }
            .onChange(of:keepWallStart) { _,_ in proposal = nil }
            .onDisappear { worker?.cancel();worker = nil }
    }
    @MainActor private func preview() async {
        guard !busy,let document,let observation else { return }
        busy = true;defer { busy = false }
        let snapshot = floor,replace = replaceLocked,keepStart = keepWallStart
        do {
            let value = try await BackgroundWork.run { try ElementDimensionOverride.propose(observation,document:document,floor:snapshot,replaceLocked:replace,keepWallStart:keepStart) }
            guard !Task.isCancelled,floor == snapshot else { return }
            proposal = value;message = nil
        } catch ElementDimensionOverride.Failure.lockedConflict {
            guard !Task.isCancelled else { return };needsReplacement = true;proposal = nil
            message = "This correction conflicts with a locked value. Confirm replacement before previewing again."
        } catch {
            guard !Task.isCancelled else { return };proposal = nil
            message = "Correction needs an exact current snapshot, valid hosts and consistent room boundaries. Evidence was retained without changing geometry."
        }
    }
}

/// Post-scan dimension entry uses the same evidence/Preview/Apply contract as
/// project edits. Only an explicit Accept writes the derived revision journal.
struct SavedPlanDimensionEditingView:View {
    let house:House
    let packageURL:URL
    let roomID:UUID
    let elementID:UUID
    let onApplied:() -> Void
    @State private var floor:ProjectLayoutRevision.Floor
    @State private var baseline:ProjectLayoutRevision.Floor
    @State private var journal:ProjectLayoutStore.Journal?
    @State private var loading = true
    @State private var busy = false
    @State private var error:String?
    @Environment(\.dismiss) private var dismiss
    init(house:House,packageURL:URL,roomID:UUID,elementID:UUID,onApplied:@escaping() -> Void) {
        self.house = house;self.packageURL = packageURL;self.roomID = roomID;self.elementID = elementID;self.onApplied = onApplied
        let seed = ProjectLayoutRevision.Floor(id:house.id,name:house.name.isEmpty ? "Floor plan" : house.name,order:0,elevation:nil,house:house,sources:[])
        _floor = State(initialValue:seed);_baseline = State(initialValue:seed)
    }
    var body:some View {
        NavigationStack {
            Form {
                if loading { ProgressView() }
                if !loading,error == nil {
                    NavigationLink("Record measurement evidence") {
                        ElementMeasurementEntryView(floor:$floor,context:.init(root:packageURL,projectID:house.id),
                            roomID:roomID,initialElementID:elementID)
                    }
                    AdjustablePlanPreview(house:floor.architecturalHouse,highlightedWallIDs:[elementID]).frame(height:280)
                    Text("Original scans and measurement evidence remain unchanged. This preview changes only a layout draft.").font(.caption)
                    Text("Accept the layout to retain this revision. Undo restores the previous layout; measurement history is retained.").font(.caption)
                }
                if let error { Text(AppLanguage.text(error)).foregroundStyle(DS.ColorToken.warning.color) }
                if journal?.history.isEmpty == false {
                    Button("Undo last layout change") { Task { await undo() } }
                        .disabled(loading || busy || floor != baseline)
                }
                if busy { ProgressView() }
            }.navigationTitle("Edit dimension")
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement:.confirmationAction) { Button("Accept") { Task { await accept() } }.disabled(loading || busy || error != nil || floor == baseline) }
                }
                .interactiveDismissDisabled(busy)
                .task {
                    do {
                        let stored = try await BackgroundWork.run { try ProjectLayoutStore.read(root:packageURL,projectID:house.id) }
                        guard !Task.isCancelled else { return }
                        if let stored {
                            guard stored.current.floors.count == 1,let saved = stored.current.floors.first,saved.house.id == house.id else { throw ProjectLayoutStore.Failure.invalid }
                            journal = stored;floor = saved;baseline = saved
                        }
                    } catch { self.error = "Measurement evidence could not be loaded. Existing data was retained." }
                    loading = false
                }
        }
    }
    @MainActor private func accept() async {
        guard !busy,!loading,error == nil,floor != baseline else { return }
        busy = true;defer { busy = false }
        let before = baseline,after = floor,old = journal
        do {
            let saved = try await BackgroundWork.run {
                if let old {
                    var next = old.current;next.revision += 1;next.floors = [after]
                    return try ProjectLayoutStore.apply(next,expectedRevision:old.current.revision,root:packageURL)
                }
                let original = ProjectLayoutRevision(projectID:house.id,revision:1,floors:[before],unresolved:[])
                let adjusted = ProjectLayoutRevision(projectID:house.id,revision:2,floors:[after],unresolved:[])
                return try ProjectLayoutStore.begin(original:original,adjusted:adjusted,root:packageURL)
            }
            journal = saved;onApplied();dismiss()
        } catch { self.error = "The draft changed. Preview the correction again." }
    }
    @MainActor private func undo() async {
        guard !busy,!loading,floor == baseline,let revision = journal?.current.revision else { return }
        busy = true;defer { busy = false }
        do {
            let restored = try await BackgroundWork.run {
                try ProjectLayoutStore.undo(root:packageURL,projectID:house.id,expectedRevision:revision)
            }
            journal = restored;onApplied();dismiss()
        } catch { self.error = "The draft changed. Preview the correction again." }
    }
}
