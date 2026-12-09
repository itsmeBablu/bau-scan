import SwiftUI

struct AdjustPlanView:View {
    let house:House
    var storyIndex:Int? = nil
    let packageURL:URL
    let onApplied:() -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var adjusted = true
    @State private var splitRooms = false
    @State private var error:String?
    @State private var journal:ProjectLayoutStore.Journal?
    @State private var captureEvidence:RoomReviewReadiness.Evidence?
    private var displayedHouse:House {
        guard let storyIndex else { return house }
        return House(id:house.id,name:house.name,stories:house.stories.filter { $0.index == storyIndex })
    }
    private var proposal:PlanAdjustmentEngine.Proposal { PlanAdjustmentEngine.propose(displayedHouse) }
    private var adjustedDisplay:House { splitRooms ? AdjustedRoomBoundaries.splitSupportedRooms(proposal.adjusted) : proposal.adjusted }
    private var acceptedHouse:House { ProjectFloorAssembly.replacingDisplayedStories(in:house,with:adjustedDisplay) }
    var body:some View {
        NavigationStack {
            GeometryReader { geometry in
                VStack(spacing:8) {
                    Picker("Preview",selection:$adjusted) { Text("Original").tag(false);Text("Adjusted").tag(true) }.pickerStyle(.segmented).padding(.horizontal)
                    AdjustablePlanPreview(house:adjusted ? adjustedDisplay : displayedHouse,highlightedWallIDs:adjusted ? Set(proposal.changes.map(\.wallID)) : [])
                        .frame(height:max(180,geometry.size.height*0.62)).layoutPriority(1)
                    ScrollView {
                        VStack(alignment:.leading,spacing:12) {
                            if adjusted && !proposal.changes.isEmpty { Text("Orange walls have proposed endpoint repairs.").font(.caption).foregroundStyle(.secondary) }
                            if let captureEvidence {
                                Text("Unresolved capture features: \(captureEvidence.features.filter { !$0.supported || $0.conflict }.count)").font(.caption)
                                if let instruction = RoomReviewReadiness.evaluate(captureEvidence).instruction { Text(instruction).font(.caption) }
                            }
                            Toggle("Separate rooms at supported walls",isOn:$splitRooms)
                            Text("Only supported endpoint repairs are proposed. Ambiguous boundaries need review.").font(.caption)
                            if journal?.history.isEmpty == false { Button("Undo last adjustment",systemImage:"arrow.uturn.backward") { undo() } }
                            ForEach(Array(Dictionary(grouping:proposal.changes,by:\.explanation).keys.sorted()),id:\.self) { explanation in
                                Text("\(proposal.changes.filter { $0.explanation == explanation }.count) walls — \(explanation)").font(.caption)
                            }
                        }.padding()
                    }.frame(maxHeight:.infinity)
                }
            }.navigationTitle("Adjust Plan")
#if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .presentationDetents([.large])
#endif
                .task { do { journal = try ProjectLayoutStore.read(root:packageURL,projectID:house.id);captureEvidence = try CaptureReviewEvidenceStore.read(in:packageURL) } catch { self.error = error.localizedDescription } }
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) { Button("Apply") { apply() }.disabled(acceptedHouse == house) }
                }
                .alert("Unable to apply",isPresented:Binding(get:{ error != nil },set:{ if !$0 { error = nil } })) { Button("OK") { error = nil } } message:{ Text(error ?? "") }
        }
    }
    private func undo() {
        do {
            guard let revision = journal?.current.revision else { return }
            try ProjectLayoutStore.undo(root:packageURL,projectID:house.id,expectedRevision:revision)
            onApplied();dismiss()
        } catch { self.error = error.localizedDescription }
    }
    private func apply() {
        do {
            let old = try ProjectLayoutStore.read(root:packageURL,projectID:house.id)
            let floor = ProjectLayoutRevision.Floor(id:house.id,name:house.name,order:0,elevation:nil,house:acceptedHouse,sources:[])
            let revision = ProjectLayoutRevision(projectID:house.id,revision:(old?.current.revision ?? 0)+1,floors:[floor],unresolved:[])
            if old == nil {
                var original = revision;original.revision = 1;original.floors[0].house = house
                var next = revision;next.revision = 2
                try ProjectLayoutStore.begin(original:original,adjusted:next,root:packageURL)
            } else { try ProjectLayoutStore.apply(revision,expectedRevision:old?.current.revision,root:packageURL) }
            onApplied();dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

/// View-only rotation. Apply writes the accepted geometry, never this display transform.
struct AdjustablePlanPreview:View {
    let house:House
    var highlightedWallIDs:Set<UUID> = []
    @State private var angle = 0.0
    @State private var resetRequest = 0
    var body:some View {
        VStack(spacing:4) {
            Plan2DView(house:RoomFeatureAlignment.rotatedPreview(house,radians:angle),highlightedWallIDs:highlightedWallIDs,resetRequest:resetRequest)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            HStack {
                Button { angle -= .pi/12 } label: { Label("Rotate left",systemImage:"rotate.left") }
                Text("\(Int((angle*180 / .pi).rounded()))°").monospacedDigit().font(.caption)
                Button { angle += .pi/12 } label: { Label("Rotate right",systemImage:"rotate.right") }
                Button { angle = 0;resetRequest += 1 } label: { Label("Reset view",systemImage:"arrow.counterclockwise") }
            }.labelStyle(.iconOnly).buttonStyle(.bordered).padding(.horizontal)
        }
    }
}
