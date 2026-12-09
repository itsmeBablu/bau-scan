import SwiftUI

/// Measurements remain in the survey coordinate frame until registration is
/// confirmed; reviewing mesh faces never modifies the source survey.
struct EnvelopeReviewView:View {
    let entry:ProjectLibraryEntry
    @State private var envelope:ArchitecturalEnvelope?
    @State private var rejected = 0
    @State private var error:String?
    @State private var windows:[ArchitecturalEnvelope.Face] = []
    var body:some View {
        List {
            if let envelope {
                Section("3D architectural outlines") { EnvelopeScenePreview(envelope:envelope) }
                Section("Capture evidence") {
                    Text("Interior surfaces in the saved Technik survey frame. Align to the architectural floor before combining captures.").font(.caption)
                    Text("Unresolved mesh components: \(rejected)")
                    if let volume = envelope.analyze().volume { Text("Enclosed volume: \(volume,format:.number.precision(.fractionLength(2))) m³") }
                    else { Text("Volume unavailable: boundary is incomplete, inferred, or inconsistently oriented.").foregroundStyle(.secondary) }
                }
                Section("Observed attic junctions") {
                    let junctions = envelope.junctionMeasurements()
                    if junctions.isEmpty { Text("Junction measurements unavailable: complete shared boundaries and a floor datum are required.").font(.caption).foregroundStyle(.secondary) }
                    ForEach(junctions) { junction in
                        VStack(alignment:.leading) {
                            Text(junction.kind).font(.headline)
                            Text("Interior angle: \(junction.interiorAngleDegrees,format:.number.precision(.fractionLength(1)))°")
                            Text("Height above floor: \(junction.heightAboveFloor,format:.number.precision(.fractionLength(2))) m")
                        }
                    }
                }
                Section("Observed dormer topology") {
                    let proposals = DormerTopology.proposals(envelope:envelope,windows:windows)
                    Text("Dormer proposals require an observed window, two cheeks, a cap and supported main-slope junctions. Missing surfaces are not filled.").font(.caption)
                    ForEach(proposals) { proposal in
                        Text(String(proposal.frontFaceID.uuidString.prefix(8))+" · "+String(proposal.observedWindowID.uuidString.prefix(8)))
                    }
                    if proposals.isEmpty { Text("No unambiguous supported dormer topology found.").font(.caption).foregroundStyle(.secondary) }
                }
                Section("Architectural faces") {
                    ForEach(envelope.faces) { face in
                        VStack(alignment:.leading) {
                            Text(face.kind.rawValue.capitalized).font(.headline)
                            Text("Area: \(face.area,format:.number.precision(.fractionLength(2))) m²")
                            if let slope = face.slopeFromHorizontal { Text("Angle from horizontal: \(slope,format:.number.precision(.fractionLength(1)))°") }
                            Text("Observed boundary vertices: \(face.vertices.count)").font(.caption)
                        }
                    }
                }
            } else if let error { Text(error) }
            else { ProgressView("Reconstructing architectural faces…") }
        }.navigationTitle("Attic / envelope review")
            .task(id:entry.id) {
                do {
                    let result = try await BackgroundWork.run {
                        let package = try TechnicalRoomPackage.read(from:entry.url)
                        guard let snapshot = TechnicalSavedMeshGeometry.latest(in:package.journal.meshes) else { throw TechnicalSavedMeshGeometry.MeshError.empty }
                        return ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true)
                    }
                    guard !Task.isCancelled else { return }
                    windows = result.faces.filter { $0.kind == .window }
                    envelope = ArchitecturalEnvelope(faces:result.faces.filter { $0.kind != .window && $0.kind != .door });rejected = result.rejectedComponents
                } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
            }
    }
}
