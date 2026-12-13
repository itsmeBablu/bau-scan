import SwiftUI

struct EnvelopeAlignmentView:View {
    let entry:ProjectLibraryEntry
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var envelope:ArchitecturalEnvelope?
    @State private var survey:[TechnicalPoint3] = []
    @State private var target:[TechnicalPoint3] = []
    @State private var error:String?
    @Environment(\.dismiss) private var dismiss
    private var surveyPoints:[TechnicalPoint3] {
        var result:[TechnicalPoint3] = []
        for p in envelope?.faces.flatMap(\.vertices) ?? [] where !result.contains(p) { result.append(p) }
        return Array(result.prefix(400))
    }
    private var floorPoints:[TechnicalPoint3] {
        floor.house.allRooms.flatMap { room in room.walls.flatMap { wall -> [TechnicalPoint3] in
            let a = room.transform.apply(wall.start),b = room.transform.apply(wall.end)
            return [.init(x:a.x,y:0,z:-a.y),.init(x:b.x,y:0,z:-b.y),.init(x:a.x,y:wall.height,z:-a.y),.init(x:b.x,y:wall.height,z:-b.y)]
        } }
    }
    private var matches:[EnvelopeRegistration.Match] { zip(survey,target).map { .init(survey:$0.0,architecture:$0.1) } }
    private var result:EnvelopeRegistration.Result? { survey.count == target.count ? try? EnvelopeRegistration.solve(matches) : nil }
    var body:some View {
        List {
            Section {
                Text("Select at least three matching, non-collinear points in the same order. Coordinates are metres, Y up. Use observed corners at different heights.").font(.caption)
                Text("Survey matches: \(survey.count) · Architectural matches: \(target.count)")
                Text("Add matching points in pairs. Selected numbers show the correspondence order; each point can be used once.").font(.caption).foregroundStyle(.secondary)
                Button("Undo last matching pair") {
                    let count = max(0,max(survey.count,target.count)-1)
                    survey = Array(survey.prefix(count));target = Array(target.prefix(count))
                }.disabled(survey.isEmpty && target.isEmpty)
                Button("Clear matches") { survey = [];target = [] }
            }
            if let envelope {
                Section("Survey vertices") {
                    EnvelopeScenePreview(envelope:envelope)
                    ForEach(Array(surveyPoints.enumerated()),id:\.offset) { i,p in
                        Button { survey.append(p) } label: {
                            HStack {
                                Text("\(i+1): "+label(p));Spacer()
                                if let selected = survey.firstIndex(of:p) { Text("#\(selected+1)").monospacedDigit() }
                            }
                        }.disabled(survey.contains(p) || survey.count >= 12 || survey.count > target.count)
                    }
                }
                Section("Architectural corners") {
                    ForEach(Array(floorPoints.enumerated()),id:\.offset) { i,p in
                        Button { target.append(p) } label: {
                            HStack {
                                Text("\(i+1): "+label(p));Spacer()
                                if let selected = target.firstIndex(of:p) { Text("#\(selected+1)").monospacedDigit() }
                            }
                        }.disabled(target.contains(p) || target.count >= 12 || target.count > survey.count)
                    }
                }
                if survey.count != target.count {
                    Text("Choose the corresponding point on the other model to complete this pair.").font(.caption).foregroundStyle(.secondary)
                } else if survey.count >= 3 && result == nil {
                    Text("These matches cannot define a consistent rigid alignment. Check the pairing and use corners spread across the room.").font(.caption).foregroundStyle(.secondary)
                }
                if let result {
                    Section("Aligned preview") {
                        EnvelopeScenePreview(envelope:result.apply(envelope))
                        Text("Maximum residual: \(result.maximumResidual,format:.number.precision(.fractionLength(3))) m")
                        Button("Apply registered envelope to draft") {
                            do { floor = try RegisteredEnvelopeApplication.apply(envelope,source:entry.reference,matches:matches,to:floor);dismiss() }
                            catch { self.error = error.localizedDescription }
                        }
                    }
                }
            } else { ProgressView() }
            if let error { Text(error) }
        }.navigationTitle("Align attic survey")
            .task {
                do {
                    envelope = try await BackgroundWork.run {
                        let package = try TechnicalRoomPackage.read(from:entry.url)
                        guard let snapshot = TechnicalSavedMeshGeometry.latest(in:package.journal.meshes) else { throw TechnicalSavedMeshGeometry.MeshError.empty }
                        return ArchitecturalEnvelope(faces:ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true).faces)
                    }
                } catch { self.error = error.localizedDescription }
            }
    }
    private func label(_ p:TechnicalPoint3) -> String { String(format:"%.2f, %.2f, %.2f",p.x,p.y,p.z) }
}
