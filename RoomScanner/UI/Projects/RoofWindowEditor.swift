import SwiftUI

struct RoofWindowEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var draftID = UUID()
    @State private var observedID:UUID?
    @State private var hostID:UUID?
    @State private var corners = Array(repeating:TechnicalPoint3(x:0,y:0,z:0),count:4)
    @State private var error:String?
    @State private var includeDormerWindows = false
    @State private var polygonal = false
    @State private var isDoor = false
    private var hosts:[ArchitecturalEnvelope.Face] { floor.envelope?.faces.filter { $0.kind == .slope || $0.kind == .ceiling || (includeDormerWindows && $0.kind == .wall) } ?? [] }
    private var detected:[InclinedOpening] {
        guard let envelope = floor.envelope else { return [] }
        let saved = Set((floor.inclinedOpenings ?? []).map(\.id))
        return InclinedOpening.proposals(observations:floor.observedRoofWindows ?? [],envelope:envelope,includeVerticalHosts:includeDormerWindows).filter { !saved.contains($0.id) }
    }
    private var opening:InclinedOpening? { hostID.map { .init(id:observedID ?? draftID,hostFaceID:$0,corners:corners,confirmed:true,polygonal:polygonal ? true : nil,elementKind:isDoor ? .door : nil) } }
    private var measurement:InclinedOpening.Measurement? {
        guard let opening,let host = hosts.first(where:{ $0.id == hostID }) else { return nil }
        return try? opening.measure(host:host)
    }
    var body:some View {
        Form {
            if let envelope = floor.envelope {
                Section("Preview opening boundary") {
                    EnvelopeScenePreview(envelope:.init(faces:envelope.faces+(measurement != nil ? [.init(id:observedID ?? draftID,kind:isDoor ? .door : .window,vertices:corners,inferred:false)] : [])))
                }
            }
            Section("Detected opening outlines") {
                Toggle("Include vertical walls and doors",isOn:$includeDormerWindows)
                Text("Review detected corners before confirming. Ambiguous or incomplete observations require manual correction.").font(.caption)
                ForEach(detected) { proposal in
                    Button(AppLanguage.text("Review opening")+" "+String(proposal.id.uuidString.prefix(8))) {
                        hostID = proposal.hostFaceID;corners = proposal.corners;observedID = proposal.id;polygonal = proposal.polygonal == true;isDoor = proposal.isDoor
                    }
                }
                if detected.isEmpty { Text("No unconfirmed opening has a unique supported host.").font(.caption).foregroundStyle(.secondary) }
            }
            Section("Observed host face") {
                Picker("Host face",selection:$hostID) {
                    Text("Choose host face").tag(Optional<UUID>.none)
                    ForEach(hosts) { face in Text(String(face.id.uuidString.prefix(8))).tag(Optional(face.id)) }
                }
                Toggle("Door outline on a vertical wall",isOn:$isDoor).onChange(of:isDoor) { _,value in if value { includeDormerWindows = true } }
                Toggle("Irregular opening outline",isOn:$polygonal)
                    .onChange(of:polygonal) { _,value in if !value { corners = Array(corners.prefix(4));while corners.count < 4 { corners.append(.init(x:0,y:0,z:0)) } } }
                if polygonal {
                    Button("Add boundary corner") { if corners.count < 128 { corners.append(corners.last ?? .init(x:0,y:0,z:0)) } }.disabled(corners.count >= 128)
                    Button("Remove last boundary corner") { if corners.count > 3 { corners.removeLast() } }.disabled(corners.count <= 3)
                }
                Text("Enter observed boundary corners in order. Irregular outlines retain their polygon; width and height are in-plane bounding spans.").font(.caption)
            }
            ForEach(corners.indices,id:\.self) { i in
                Section("Corner \(i+1)") {
                    TextField("X",value:coordinate(i,\.x),format:.number)
                    TextField("Height Y",value:coordinate(i,\.y),format:.number)
                    TextField("Z",value:coordinate(i,\.z),format:.number)
                }
            }
            Section {
                if let measurement {
                    Text("Width: \(measurement.width,format:.number.precision(.fractionLength(3))) m")
                    Text("Height in host plane: \(measurement.height,format:.number.precision(.fractionLength(3))) m")
                    if measurement.usesBoundingSpans { Text("Dimensions are bounding spans, not individual edge lengths.").font(.caption) }
                    Button("Confirm opening outline") { save() }
                } else { Text("Corners must form a valid outline within the selected host plane.").font(.caption) }
                if let error { Text(error) }
            }
            Section("Confirmed opening outlines") {
                ForEach(floor.inclinedOpenings ?? []) { opening in Text(String(opening.id.uuidString.prefix(8))) }
                    .onDelete { floor.inclinedOpenings?.remove(atOffsets:$0) }
            }
        }.navigationTitle("Opening outlines")
    }
    private func coordinate(_ index:Int,_ key:WritableKeyPath<TechnicalPoint3,Double>) -> Binding<Double> {
        Binding(get:{ corners.indices.contains(index) ? corners[index][keyPath:key] : 0 },set:{ value in
            guard corners.indices.contains(index) else { return };corners[index][keyPath:key] = value
        })
    }
    private func save() {
        guard let proposed = opening,measurement != nil else { return }
        var opening = proposed
        if let observedID { opening.id = observedID }
        var values = floor.inclinedOpenings ?? []
        guard !values.contains(where:{ $0.hostFaceID == opening.hostFaceID && $0.corners == opening.corners }) else { error = "This opening is already saved.";return }
        values.append(opening);floor.inclinedOpenings = values;observedID = nil;draftID = UUID();error = nil
    }
}


struct EnvelopeFaceEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var selected:UUID?
    @State private var vertices:[TechnicalPoint3] = []
    @State private var error:String?
    private var candidate:ArchitecturalEnvelope? {
        guard let selected,let envelope = floor.envelope else { return nil }
        return try? envelope.replacing(faceID:selected,vertices:vertices,openings:floor.inclinedOpenings ?? [])
    }
    var body:some View {
        Form {
            Section("Observed face") {
                Picker("Face",selection:$selected) {
                    Text("Choose face").tag(Optional<UUID>.none)
                    ForEach(floor.envelope?.faces ?? []) { face in Text(face.kind.rawValue+" · "+String(face.id.uuidString.prefix(8))).tag(Optional(face.id)) }
                }.onChange(of:selected) { _,id in vertices = floor.envelope?.faces.first(where:{$0.id == id})?.vertices ?? [] }
                Text("Coordinates are metres, Y up. Shared corners move together. Original reconstructed vertices remain retained; the source scan mesh is unchanged.").font(.caption)
            }
            if let preview = candidate ?? floor.envelope { Section("Preview") { EnvelopeScenePreview(envelope:preview) } }
            if let face = floor.envelope?.faces.first(where:{$0.id == selected}),vertices.count == face.vertices.count {
                Section("Drag face corners") {
                    EnvelopeFaceDragView(face:face,vertices:$vertices).id(face.id)
                    Text("Choose the face plane or 3D axes. Apply stays unavailable if neighbouring faces or hosted openings would become invalid.").font(.caption)
                }
            }
            ForEach(vertices.indices,id:\.self) { i in
                Section("Vertex \(i+1)") {
                    TextField("X",value:$vertices[i].x,format:.number)
                    TextField("Height Y",value:$vertices[i].y,format:.number)
                    TextField("Z",value:$vertices[i].z,format:.number)
                }
            }
            Section {
                Button("Apply face correction to draft") {
                    guard let candidate else { error = "The polygon or a hosted opening is invalid. Review the shared corners.";return }
                    floor.envelope = candidate
                }.disabled(candidate == nil || candidate == floor.envelope)
                if selected != nil && candidate == nil { Text("Correction must keep incident faces planar and hosted openings within their face.").font(.caption).foregroundStyle(.secondary) }
                if let error { Text(error) }
            }
        }.navigationTitle("Edit attic faces")
    }
}
