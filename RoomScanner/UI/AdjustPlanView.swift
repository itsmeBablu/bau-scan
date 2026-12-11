import SwiftUI

struct AdjustPlanView:View {
    let house:House
    var storyIndex:Int? = nil
    let packageURL:URL
    let onApplied:() -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var adjusted = true
    @State private var splitRooms = false
    @State private var repairLimit = 0.05
    @State private var error:String?
    @State private var journal:ProjectLayoutStore.Journal?
    @State private var captureEvidence:RoomReviewReadiness.Evidence?
    private var displayedHouse:House {
        guard let storyIndex else { return house }
        return House(id:house.id,name:house.name,stories:house.stories.filter { $0.index == storyIndex })
    }
    private var proposal:PlanAdjustmentEngine.Proposal { PlanAdjustmentEngine.propose(displayedHouse,lockedWalls:journal?.current.floors.first.map(LayoutMeasurementResolution.lockedWalls) ?? [],tolerance:repairLimit) }
    private var adjustedDisplay:House { splitRooms ? AdjustedRoomBoundaries.splitSupportedRooms(proposal.adjusted) : proposal.adjusted }
    private var acceptedHouse:House { ProjectFloorAssembly.replacingDisplayedStories(in:house,with:adjustedDisplay) }
    var body:some View {
        NavigationStack {
            GeometryReader { geometry in
                VStack(spacing:8) {
                    Picker("Preview",selection:$adjusted) { Text("Original").tag(false);Text("Adjusted").tag(true) }.pickerStyle(.segmented).padding(.horizontal)
                    AdjustablePlanPreview(house:adjusted ? adjustedDisplay : displayedHouse,highlightedWallIDs:adjusted ? Set(proposal.changes.map(\.wallID)) : [],persistenceKey:house.id.uuidString)
                        .frame(height:max(180,geometry.size.height*0.62)).layoutPriority(1)
                    ScrollView {
                        VStack(alignment:.leading,spacing:12) {
                            if adjusted && !proposal.changes.isEmpty { Text("Orange walls have proposed endpoint repairs.").font(.caption).foregroundStyle(.secondary) }
                            if let captureEvidence {
                                Text("Unresolved capture features: \(captureEvidence.features.filter { !$0.supported || $0.conflict }.count)").font(.caption)
                                if let instruction = RoomReviewReadiness.evaluate(captureEvidence).instruction { Text(instruction).font(.caption) }
                            }
                            Toggle("Separate rooms at supported walls",isOn:$splitRooms)
                            Picker("Maximum endpoint movement",selection:$repairLimit) {
                                Text("1 cm").tag(0.01)
                                Text("3 cm").tag(0.03)
                                Text("5 cm").tag(0.05)
                            }
                            Text("The movement limit controls proposed repairs; it is not measurement accuracy. Real angles and locked walls are retained.").font(.caption).foregroundStyle(.secondary)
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
            try ProjectLayoutStore.applyHouseAdjustment(original:house,adjusted:acceptedHouse,
                expectedRevision:journal?.current.revision,root:packageURL)
            onApplied();dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

/// Layout-wide view alignment + North compass persistence; geometry dimensions stay intact.
struct AdjustablePlanPreview:View {
    let house:House
    var highlightedWallIDs:Set<UUID> = []
    var architecturalFeatures:[ArchitecturalFeature] = []
    var roofWindows:[InclinedOpening] = []
    var persistenceKey:String? = nil
    @State private var angle = 0.0
    @State private var resetRequest = 0
    @State private var loaded = false
    private var degrees:Int {
        let deg = (angle*180 / .pi).rounded()
        let wrapped = ((Int(deg)+180)%360+360)%360 - 180
        return wrapped == -180 ? 180 : wrapped
    }
    var body:some View {
        VStack(spacing:DS.Spacing.xs) {
            Plan2DView(house:RoomFeatureAlignment.rotatedPreview(house,radians:angle),highlightedWallIDs:highlightedWallIDs,resetRequest:resetRequest,architecturalFeatures:rotatedFeatures,roofWindows:rotatedWindows,avoidRoomLabelCollisions:true,layoutRotationRadians:angle,northKey:persistenceKey)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            ViewThatFits(in:.horizontal) {
                rotationControls
                ScrollView(.horizontal) { rotationControls }.scrollIndicators(.hidden)
            }.padding(.horizontal)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let persistenceKey,let saved = UserDefaults.standard.object(forKey:"plan.align."+persistenceKey) as? Double,saved.isFinite {
                angle = saved
            }
        }
        .onChange(of:angle) { _,value in
            if let persistenceKey { UserDefaults.standard.set(value,forKey:"plan.align."+persistenceKey) }
        }
    }
    private var rotationControls:some View {
        HStack(spacing:DS.Spacing.s) {
            Button {
                withAnimation(.snappy) { angle = RoomFeatureAlignment.orthogonalSnapAngle(house); resetRequest += 1 }
            } label: { Label("Align walls",systemImage:"square.grid.2x2") }
            .buttonStyle(.bordered)
            Button { angle -= .pi/12 } label: { Label("Rotate left",systemImage:"rotate.left") }
                .labelStyle(.iconOnly).buttonStyle(.bordered)
            Button { angle -= .pi/180 } label: { Text("-1°").font(.caption).monospacedDigit() }
                .buttonStyle(.bordered)
            Text("\(degrees)°").monospacedDigit().font(.caption.weight(.semibold)).frame(minWidth:36)
            Button { angle += .pi/180 } label: { Text("+1°").font(.caption).monospacedDigit() }
                .buttonStyle(.bordered)
            Button { angle += .pi/12 } label: { Label("Rotate right",systemImage:"rotate.right") }
                .labelStyle(.iconOnly).buttonStyle(.bordered)
            Button { withAnimation(.snappy) { angle = 0; resetRequest += 1 } } label: { Label("Reset view",systemImage:"arrow.counterclockwise") }
                .labelStyle(.iconOnly).buttonStyle(.bordered)
        }
    }
    private var rotatedFeatures:[ArchitecturalFeature] {
        let transform = Transform2D(translation:.zero,rotation:angle)
        return architecturalFeatures.map { feature in var value = feature;value.footprint = feature.footprint.map(transform.apply);return value }
    }
    private var rotatedWindows:[InclinedOpening] {
        let transform = Transform2D(translation:.zero,rotation:angle)
        return roofWindows.map { opening in
            var value = opening
            value.corners = opening.corners.map { point in
                let p = transform.apply(.init(x:point.x,y:-point.z))
                return .init(x:p.x,y:point.y,z:-p.y)
            }
            return value
        }
    }
}
