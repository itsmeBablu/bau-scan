import SwiftUI

struct StairLinkEditor:View {
    let floors:[ProjectLayoutRevision.Floor]
    @Binding var links:[ProjectStairLink]
    @State private var lower:UUID?
    @State private var upper:UUID?
    @State private var lowerLanding:UUID?
    @State private var upperLanding:UUID?
    @State private var flight:UUID?
    @State private var error:String?
    var body:some View {
        Form {
            Section("Lower floor") {
                Picker("Floor",selection:$lower) { Text("Choose floor").tag(Optional<UUID>.none);ForEach(floors) { Text($0.name).tag(Optional($0.id)) } }
                    .onChange(of:lower) { _,_ in lowerLanding = nil }
                landingPicker("Landing",floorID:lower,selection:$lowerLanding)
            }
            Section("Upper floor") {
                Picker("Floor",selection:$upper) { Text("Choose floor").tag(Optional<UUID>.none);ForEach(floors) { Text($0.name).tag(Optional($0.id)) } }
                    .onChange(of:upper) { _,_ in upperLanding = nil }
                landingPicker("Landing",floorID:upper,selection:$upperLanding)
            }
            Section {
                Picker("Observed flight",selection:$flight) {
                    Text("No flight geometry").tag(Optional<UUID>.none)
                    ForEach(floors.flatMap { $0.architecturalFeatures ?? [] }.filter { $0.kind == .stairFlight && ObservedStairSurface.vertices($0) != nil }) { feature in
                        Text(String(feature.id.uuidString.prefix(8))).tag(Optional(feature.id))
                    }
                }
                Text("Mark the observed landings in Review beams and stairs first. Linking floors does not infer a floor elevation or count the stairwell void as floor area.").font(.caption)
                Button("Link landings") { add() }.disabled(lowerLanding == nil || upperLanding == nil)
                if let error { Text(error) }
            }
            Section("Linked landings") {
                ForEach(links) { link in Text((floors.first { $0.id == link.lowerFloorID }?.name ?? "?")+" → "+(floors.first { $0.id == link.upperFloorID }?.name ?? "?")) }
                    .onDelete { links.remove(atOffsets:$0) }
            }
        }.navigationTitle("Stairs between floors")
    }
    private func landingPicker(_ title:String,floorID:UUID?,selection:Binding<UUID?>) -> some View {
        Picker(title,selection:selection) {
            Text("Choose landing").tag(Optional<UUID>.none)
            ForEach(floors.first(where:{ $0.id == floorID })?.architecturalFeatures?.filter { $0.kind == .landing } ?? []) { Text(String($0.id.uuidString.prefix(8))).tag(Optional($0.id)) }
        }
    }
    private func add() {
        guard let lower,let upper,let lowerLanding,let upperLanding else { return }
        let link = ProjectStairLink(id:UUID(),lowerFloorID:lower,upperFloorID:upper,lowerLandingID:lowerLanding,upperLandingID:upperLanding,flightID:flight)
        do {
            try link.validate(floors:floors)
            guard !links.contains(where:{ $0.lowerLandingID == lowerLanding && $0.upperLandingID == upperLanding }) else { return }
            links.append(link);error = nil
        } catch { self.error = AppLanguage.text("Check floor order, landing positions and flight endpoint heights before linking.") }
    }
}
