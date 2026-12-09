import SwiftUI

struct RoofWindowEditor:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var observedID:UUID?
    @State private var hostID:UUID?
    @State private var corners = Array(repeating:TechnicalPoint3(x:0,y:0,z:0),count:4)
    @State private var error:String?
    @State private var includeDormerWindows = false
    private var hosts:[ArchitecturalEnvelope.Face] { floor.envelope?.faces.filter { $0.kind == .slope || $0.kind == .ceiling || (includeDormerWindows && $0.kind == .wall) } ?? [] }
    private var detected:[InclinedOpening] {
        guard let envelope = floor.envelope else { return [] }
        let saved = Set((floor.inclinedOpenings ?? []).map(\.id))
        return InclinedOpening.proposals(observations:floor.observedRoofWindows ?? [],envelope:envelope,includeVerticalHosts:includeDormerWindows).filter { !saved.contains($0.id) }
    }
    private var opening:InclinedOpening? { hostID.map { .init(id:UUID(),hostFaceID:$0,corners:corners,confirmed:true) } }
    private var measurement:InclinedOpening.Measurement? {
        guard let opening,let host = hosts.first(where:{ $0.id == hostID }) else { return nil }
        return try? opening.measure(host:host)
    }
    var body:some View {
        Form {
            Section("Detected roof windows") {
                Toggle("Include observed vertical dormer windows",isOn:$includeDormerWindows)
                Text("Review detected corners before confirming. Ambiguous or incomplete observations require manual correction.").font(.caption)
                ForEach(detected) { proposal in
                    Button("Review window "+String(proposal.id.uuidString.prefix(8))) {
                        hostID = proposal.hostFaceID;corners = proposal.corners;observedID = proposal.id
                    }
                }
                if detected.isEmpty { Text("No unconfirmed rectangular window has a unique inclined host.").font(.caption).foregroundStyle(.secondary) }
            }
            Section("Inclined host") {
                Picker("Host face",selection:$hostID) {
                    Text("Choose slope").tag(Optional<UUID>.none)
                    ForEach(hosts) { face in Text(String(face.id.uuidString.prefix(8))).tag(Optional(face.id)) }
                }
                Text("Enter four observed opening corners in order around its boundary, in the registered floor frame (metres, Y up).").font(.caption)
            }
            ForEach(0..<4,id:\.self) { i in
                Section("Corner \(i+1)") {
                    TextField("X",value:$corners[i].x,format:.number)
                    TextField("Height Y",value:$corners[i].y,format:.number)
                    TextField("Z",value:$corners[i].z,format:.number)
                }
            }
            Section {
                if let measurement {
                    Text("Width: \(measurement.width,format:.number.precision(.fractionLength(3))) m")
                    Text("Height in host plane: \(measurement.height,format:.number.precision(.fractionLength(3))) m")
                    Button("Confirm roof window") { save() }
                } else { Text("Corners must form a rectangle within the selected host plane.").font(.caption) }
                if let error { Text(error) }
            }
            Section("Confirmed roof windows") {
                ForEach(floor.inclinedOpenings ?? []) { opening in Text(String(opening.id.uuidString.prefix(8))) }
                    .onDelete { floor.inclinedOpenings?.remove(atOffsets:$0) }
            }
        }.navigationTitle("Roof windows")
    }
    private func save() {
        guard let proposed = opening,measurement != nil else { return }
        var opening = proposed
        if let observedID { opening.id = observedID }
        var values = floor.inclinedOpenings ?? []
        guard !values.contains(where:{ $0.hostFaceID == opening.hostFaceID && $0.corners == opening.corners }) else { error = "This opening is already saved.";return }
        values.append(opening);floor.inclinedOpenings = values;observedID = nil;error = nil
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
                    Text("Corners move in the selected face plane. Apply stays unavailable if neighbouring faces or hosted openings would become invalid.").font(.caption)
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
