import SwiftUI

struct RoomAlignmentView:View {
    let candidate:House
    let floor:ProjectLayoutRevision.Floor
    let reference:ProjectReference
    let onAccept:(ProjectLayoutRevision.Floor)->Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var local:[Point2D] = []
    @State private var target:[Point2D] = []
    @State private var proposals:[RoomFeatureAlignment.Proposal] = []
    @State private var error:String?
    private var solution:RoomFeatureAlignment.Result? {
        guard local.count == target.count else { return nil }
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
                        if let preview = try? assembled(solution.transform) {
                            Text("Combined placement preview").font(.headline)
                            Plan2DView(house:preview.house).frame(height:300)
                        }
                        Button("Add aligned capture") { accept(solution.transform) }
                    } else { Text("Select consistent matching features to preview placement.").font(.caption) }
                    Button("Clear matches") { local = [];target = [] }
                }.padding()
            }.navigationTitle("Match room features")
                .task {
                    let candidate = candidate,targetHouse = floor.house
                    proposals = (try? await BackgroundWork.run { RoomFeatureAlignment.proposals(candidate:candidate,floor:targetHouse) }) ?? []
                }
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } } }
                .alert("Alignment error",isPresented:Binding(get:{ error != nil },set:{ if !$0 { error = nil } })) { Button("OK") { error = nil } } message:{ Text(error ?? "") }
        }
    }
    private func assembled(_ transform:Transform2D) throws -> ProjectLayoutRevision.Floor {
        let existing = ProjectFloorAssembly.Observation(reference:floor.sources.first ?? reference,house:floor.house,placement:nil,sharedCoordinateFrame:true)
        let incoming = ProjectFloorAssembly.Observation(reference:reference,house:candidate,placement:transform,sharedCoordinateFrame:false)
        var result = try ProjectFloorAssembly.assemble(id:floor.id,name:floor.name,order:floor.order,elevation:floor.elevation,observations:[existing,incoming])
        result.sources = Array(Set(floor.sources+[reference])).sorted { $0.id < $1.id }
        result.alternativeRoomIDs = floor.alternativeRoomIDs
        result.architecturalFeatures = floor.architecturalFeatures
        result.wallMeasurements = floor.wallMeasurements
        result.fieldWallLengths = floor.fieldWallLengths
        result.openingResolutions = floor.openingResolutions
        result.floorSeparation = floor.floorSeparation
        result.fieldPlacementCorrections = floor.fieldPlacementCorrections
        result.envelope = floor.envelope
        result.inclinedOpenings = floor.inclinedOpenings
        result.observedRoofWindows = floor.observedRoofWindows
        result.envelopeRegistration = floor.envelopeRegistration
        // A new source changes the joint system; keep its previous record in
        // Undo history rather than presenting it as validation of this system.
        result.jointPlacement = nil
        let matches = zip(local,target).map { RoomFeatureAlignment.Match(local:$0.0,floor:$0.1) }
        let fit = try RoomFeatureAlignment.solve(matches)
        let registration = RoomFeatureAlignment.Record(source:reference,roomIDs:candidate.allRooms.map(\.id),matches:matches,transform:fit.transform,maximumResidual:fit.maximumResidual)
        try registration.validate()
        result.roomRegistrations = (floor.roomRegistrations ?? []).filter { $0.source != reference }+[registration]
        return result
    }
    private func accept(_ transform:Transform2D) {
        do { onAccept(try assembled(transform));dismiss() }
        catch { self.error = error.localizedDescription }
    }
}

struct FeatureSelectionPlan:View {
    let house:House
    @Binding var selected:[Point2D]
    private var points:[Point2D] {
        Array(Set(house.allRooms.flatMap { room in
            (room.walls.flatMap { [$0.start,$0.end] }+room.openings.flatMap { [$0.segment.start,$0.segment.end] }).map(room.transform.apply)
        })).sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
    }
    var body:some View {
        GeometryReader { geometry in
            let bounds = house.bounds
            let scale = min((geometry.size.width-24)/max(bounds.width,0.1),(geometry.size.height-24)/max(bounds.height,0.1))
            let map:(Point2D)->CGPoint = { p in CGPoint(x:12+(p.x-bounds.minX)*scale,y:geometry.size.height-12-(p.y-bounds.minY)*scale) }
            Canvas { context,_ in
                for room in house.allRooms { for wall in room.walls {
                    var path = Path();path.move(to:map(room.transform.apply(wall.start)));path.addLine(to:map(room.transform.apply(wall.end)))
                    context.stroke(path,with:.color(.primary),lineWidth:1)
                } }
            }
            ForEach(Array(points.enumerated()),id:\.offset) { _,point in
                Button { if selected.count < 12 { selected.append(point) } } label: {
                    Circle().fill(selected.contains(point) ? Color.orange : Color.blue).frame(width:12,height:12)
                }.buttonStyle(.plain).frame(width:28,height:28).position(map(point))
            }
            ForEach(Array(selected.enumerated()),id:\.offset) { index,point in
                Text(String(index+1)).font(.caption.bold()).offset(x:10,y:-12).position(map(point)).allowsHitTesting(false)
            }
        }.background(.quaternary,in:RoundedRectangle(cornerRadius:DS.Radius.panel))
    }
}
