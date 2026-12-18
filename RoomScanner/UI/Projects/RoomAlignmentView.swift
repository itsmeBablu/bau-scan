import SwiftUI

struct RoomAlignmentView:View {
    let candidate:House
    let floor:ProjectLayoutRevision.Floor
    let reference:ProjectReference
    let onAccept:(ProjectLayoutRevision.Floor)throws->Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var local:[Point2D] = []
    @State private var target:[Point2D] = []
    @State private var proposals:[RoomFeatureAlignment.Proposal] = []
    @State private var requiresCornerReview = false
    @State private var error:String?
    @State private var baseline:ProjectLayoutRevision.Floor?
    @State private var generation = UUID()
    @State private var submitting = false
    private var alreadyIncluded:Bool {
        floor.sources.contains {$0.kind == reference.kind && $0.itemID == reference.itemID}
    }
    private var solution:RoomFeatureAlignment.Result? {
        guard baseline == floor,!alreadyIncluded,local.count == target.count else { return nil }
        return try? RoomFeatureAlignment.solve(zip(local,target).map { .init(local:$0.0,floor:$0.1) })
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:16) {
                    Text("Select matching doorway jambs or corners in the same order on both plans. Use at least two distinct points.").font(.callout)
                    if !proposals.isEmpty {
                        Text("Doorway and corner proposals").font(.headline)
                        Text("Review the combined preview before adding. Similar rooms can produce more than one plausible placement.").font(.caption)
                        ForEach(Array(proposals.prefix(8).enumerated()),id:\.element.id) { index,proposal in
                            Button("Preview placement \(index+1) · \(proposal.supportingCorners) supporting corners") {
                                local = proposal.matches.map(\.local);target = proposal.matches.map(\.floor)
                            }
                        }
                    }
                    if requiresCornerReview {
                        Text("Some corners have more than one possible match. Select the same physical features manually.").font(.caption).foregroundStyle(.secondary)
                    }
                    if proposals.count > 8 {
                        Text("More placements are possible. Select matching features manually if none of these fit.").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("Saved capture")
                    FeatureSelectionPlan(house:candidate,selected:$local).frame(height:230)
                    Text(floor.name)
                    FeatureSelectionPlan(house:floor.house,selected:$target).frame(height:230)
                    if let solution {
                        Text("Maximum alignment residual: \(solution.maximumResidual,format:.number.precision(.fractionLength(3))) m").font(.caption)
                        if let quality = RegistrationQuality.report(matches:zip(local,target).map { .init(local:$0.0,floor:$0.1) },transform:solution.transform) {
                            Text(RegistrationQuality.summary(quality,locale:locale)).font(.caption)
                            Text("Selected points are geometric correspondences. Doorway or corner meaning must be confirmed by you; residuals are not physical accuracy.").font(.caption).foregroundStyle(.secondary)
                        }
                        if let preview = try? assembled() {
                            Text("Combined placement preview").font(.headline)
                            Plan2DView(house:preview.house).frame(height:300)
                        }
                        Button("Add aligned capture") { accept() }
                    } else { Text("Select consistent matching features to preview placement.").font(.caption) }
                    Button("Clear matches") { local = [];target = [] }
                }.padding()
            }.navigationTitle("Match room features")
                .task {
                    if baseline == nil { baseline = floor }
                    guard baseline == floor else { error = AppLanguage.text("The draft changed. Reopen room alignment.");return }
                    guard !alreadyIncluded else { error = AppLanguage.text("This capture is already part of this floor.");return }
                    let candidate = candidate,targetHouse = floor.house,epoch = generation
                    let found = (try? await BackgroundWork.run { RoomFeatureAlignment.discover(candidate:candidate,floor:targetHouse) }) ?? .init()
                    guard !Task.isCancelled,!submitting,generation == epoch else { return }
                    proposals = found.proposals;requiresCornerReview = found.requiresCornerReview
                }
                .onChange(of:floor) { _,_ in
                    guard !submitting else { return }
                    generation = UUID();local = [];target = [];proposals = [];requiresCornerReview = false
                    error = AppLanguage.text("The draft changed. Reopen room alignment.")
                }
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } } }
                .alert("Alignment error",isPresented:Binding(get:{ error != nil },set:{ if !$0 { error = nil } })) { Button("OK") { error = nil } } message:{ Text(error ?? "") }
        }
    }
    private func assembled() throws -> ProjectLayoutRevision.Floor {
        guard baseline == floor else { throw ProjectLayoutStore.Failure.stale }
        guard local.count == target.count else { throw RoomFeatureAlignment.Failure.insufficientEvidence }
        let matches = zip(local,target).map { RoomFeatureAlignment.Match(local:$0.0,floor:$0.1) }
        return try ProjectFloorAssembly.addingAlignedCapture(candidate,reference:reference,matches:matches,to:floor)
    }
    private func accept() {
        guard !submitting else { return }
        do {
            let result = try assembled();submitting = true
            try onAccept(result);dismiss()
        }
        catch ProjectLayoutStore.Failure.stale { submitting = false;error = AppLanguage.text("The draft changed. Reopen room alignment.") }
        catch ProjectFloorAssembly.Failure.duplicateSource { submitting = false;error = AppLanguage.text("This capture is already part of this floor.") }
        catch { submitting = false;self.error = error.localizedDescription }
    }

}

struct FeatureSelectionPlan:View {
    let house:House
    @Binding var selected:[Point2D]
    var maximumSelectionCount = 12
    var allowsDrawingPositions = false
    @State private var viewport = FeatureSelectionViewport()
    @GestureState private var pinch:MagnifyGesture.Value?
    @GestureState private var translation = CGSize.zero
    private var points:[Point2D] {
        Array(Set(house.allRooms.flatMap { room in
            (room.walls.flatMap { [$0.start,$0.end] }+room.openings.flatMap { [$0.segment.start,$0.segment.end] }).map(room.transform.apply)
        })).filter { $0.x.isFinite && $0.y.isFinite }
            .sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
    }
    var body:some View {
        VStack(spacing:4) {
            GeometryReader { geometry in
                let size = Size2D(width:geometry.size.width,depth:geometry.size.height)
                let bounds = house.bounds
                let magnified = pinch.map { viewport.zoomed(to:viewport.zoom*$0.magnification,
                    at:.init(x:$0.startAnchor.x*size.width,y:$0.startAnchor.y*size.depth),bounds:bounds,size:size) } ?? viewport
                let shown = FeatureSelectionViewport(zoom:magnified.zoom,offset:magnified.offset + .init(x:translation.width,y:translation.height)).bounded(bounds:bounds,size:size)
                let map:(Point2D)->CGPoint = { p in
                    let q = shown.screen(p,bounds:bounds,size:size)
                    return CGPoint(x:q.x,y:q.y)
                }
                Canvas { context,_ in
                    for room in house.allRooms { for wall in room.walls {
                        var path = Path();path.move(to:map(room.transform.apply(wall.start)));path.addLine(to:map(room.transform.apply(wall.end)))
                        context.stroke(path,with:.color(.primary),lineWidth:1)
                    } }
                    if allowsDrawingPositions,selected.count == 2 {
                        var cut = Path();cut.move(to:map(selected[0]));cut.addLine(to:map(selected[1]))
                        context.stroke(cut,with:.color(.orange),style:.init(lineWidth:2,dash:[5,3]))
                    }
                    for point in (allowsDrawingPositions ? Array(Set(points+selected)) : points) {
                        let p = map(point)
                        context.fill(Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12)),with:.color(selected.contains(point) ? .orange : .blue))
                    }
                    for (index,point) in selected.enumerated() {
                        let p = map(point)
                        context.draw(Text(String(index+1)).font(.caption.bold()),at:CGPoint(x:p.x+10,y:p.y-12))
                    }
                }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { value in
                    let location = Point2D(x:value.location.x,y:value.location.y)
                    let candidates = allowsDrawingPositions ? Array(Set(points+selected)) : points
                    if let point = shown.pick(at:location,points:candidates,bounds:bounds,size:size) { toggle(point) }
                    else if allowsDrawingPositions,let point = shown.planPoint(at:location,bounds:bounds,size:size) { toggle(point) }
                })
                .simultaneousGesture(DragGesture(minimumDistance:8)
                    .updating($translation) { value,state,_ in state = value.translation }
                    .onEnded { value in
                        viewport.offset = viewport.offset + .init(x:value.translation.width,y:value.translation.height)
                        viewport = viewport.bounded(bounds:bounds,size:size)
                    },including:viewport.zoom > 1 ? .all : .none)
                .simultaneousGesture(MagnifyGesture()
                    .updating($pinch) { value,state,_ in state = value }
                    .onEnded { value in
                        viewport = viewport.zoomed(to:viewport.zoom*value.magnification,
                            at:.init(x:value.startAnchor.x*size.width,y:value.startAnchor.y*size.depth),bounds:bounds,size:size)
                    })
                .clipped()
                .accessibilityRepresentation {
                    VStack {
                        ForEach(Array((allowsDrawingPositions ? Array(Set(points+selected)) : points).enumerated()),id: \.offset) { index,point in
                            Button { toggle(point) } label: { Text("Corner or jamb \(index+1)") }
                                .accessibilityAddTraits(selected.contains(point) ? .isSelected : [])
                        }
                    }
                }
                .overlay(alignment:.topTrailing) {
                    HStack(spacing:12) {
                        Button { viewport = viewport.zoomed(to:viewport.zoom/2,at:.init(x:size.width/2,y:size.depth/2),bounds:bounds,size:size) } label: { Image(systemName:"minus.magnifyingglass") }.accessibilityLabel("Zoom out").disabled(viewport.zoom <= 1)
                        Button { viewport = viewport.zoomed(to:viewport.zoom*2,at:.init(x:size.width/2,y:size.depth/2),bounds:bounds,size:size) } label: { Image(systemName:"plus.magnifyingglass") }.accessibilityLabel("Zoom in").disabled(viewport.zoom >= FeatureSelectionViewport.maximumZoom)
                        Button { viewport = .init() } label: { Image(systemName:"arrow.up.left.and.arrow.down.right") }.accessibilityLabel("Fit plan")
                    }.buttonStyle(.bordered).padding(6)
                }
            }
            Text("Pinch to zoom. Drag the enlarged plan. Tap a point again to remove it.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .background(.quaternary,in:RoundedRectangle(cornerRadius:DS.Radius.panel))
        .onChange(of:house) { _,_ in viewport = .init() }
    }
    private func toggle(_ point:Point2D) {
        if let index = selected.firstIndex(of:point) { selected.remove(at:index) }
        else if selected.count < maximumSelectionCount { selected.append(point) }
    }
}
