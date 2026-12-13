import SwiftUI

struct ProjectLayoutEditor:View {
    let projectID:UUID
    var projectName:String = "Project"
    let entries:[ProjectLibraryEntry]
    let root:URL
    var onRescanRoom:(() -> Void)? = nil
    @State private var journal:ProjectLayoutStore.Journal?
    @State private var floors:[ProjectLayoutRevision.Floor] = []
    @State private var stairLinks:[ProjectStairLink] = []
    @State private var error:String?
    @State private var loading = false
    @State private var selected:UUID?
    @State private var selectedDimension:DimensionSelection?
    private struct DimensionSelection:Hashable { var roomID:UUID;var elementID:UUID }
    @State private var alignment:AlignmentRequest?
    private struct AlignmentRequest:Identifiable { let id = UUID();let house:House;let reference:ProjectReference;let floorID:UUID }
    private var sources:[ProjectLibraryEntry] { entries.filter { [.room,.house].contains($0.reference.kind) } }
    var body:some View {
        List {
            Section("Floors") {
                ForEach($floors) { $floor in
                    VStack(alignment:.leading) {
                        TextField("Floor name",text:$floor.name)
                        Text("Net floor area: \(floor.areas.netFloorArea,format:.number.precision(.fractionLength(2))) m²").font(.caption)
                        if !floor.areas.boundaryComplete { Text("Floor boundary needs review · area is provisional").font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
                        if let separation = floor.floorSeparation,!separation.unassignedElementIDs.isEmpty {
                            Text("\(separation.unassignedElementIDs.count) elements could not be assigned to a floor. Original capture retained.").font(.caption).foregroundStyle(DS.ColorToken.warning.color)
                        }
                        NavigationLink("Review boundary support") { PlanBoundaryReviewView(house:floor.architecturalHouse) }
                        NavigationLink("Element checks") { ElementCheckReviewView(floor:$floor,context:.init(root:root,projectID:projectID,onRescanRoom:onRescanRoom)) }
                        Stepper("Order: \(floor.order)",value:$floor.order,in:-20...200)
                        TextField("Elevation in metres (unknown if empty)",value:$floor.elevation,format:.number)
                        Button("Open floor plan") { selected = floor.id }
                        NavigationLink("Adjust Plan") { ProjectFloorAdjustmentView(floor:$floor) }
                        NavigationLink("Choose overlapping observations") { RoomObservationSelectionView(floor:$floor) }
                        NavigationLink("Wall measurements") { WallMeasurementEditor(floor:$floor) }
                        NavigationLink("Shared openings") { SharedOpeningReviewView(floor:$floor) }
                        NavigationLink("Joint source placement") { JointRoomPlacementView(floor:$floor) }
                        NavigationLink("Commercial room suggestions") { RoomUseSuggestionView(floor:$floor) }
                        NavigationLink("Pillars, beams and stairs") { ArchitecturalFeatureEditor(floor:$floor) }
                        NavigationLink("Stairwell openings") { StairOpeningEditor(floor:$floor) }
                        if floor.envelope != nil {
                            NavigationLink("Edit attic faces") { EnvelopeFaceEditor(floor:$floor) }
                            NavigationLink("Window and door outlines") { RoofWindowEditor(floor:$floor) }
                        }
                        ForEach(entries.filter { $0.reference.kind == .technicalRoom }) { survey in
                            NavigationLink("Align attic survey: "+survey.title) { EnvelopeAlignmentView(entry:survey,floor:$floor) }
                        }
                    }
                }.onDelete { floors.remove(atOffsets:$0) }
            }
            Section("Add saved capture") {
                Text("Add each physical floor once. Overlapping captures require feature matching before they can be combined.").font(.caption)
                ForEach(sources) { entry in
                    Menu(entry.title) {
                        Button("Add as separate floor") { Task { await add(entry) } }
                        ForEach(floors) { floor in
                            Button("Match to "+floor.name) { Task { await prepareAlignment(entry,floorID:floor.id) } }
                        }
                    }.disabled(loading)
                }
            }
            Section { NavigationLink("Stairs between floors") { StairLinkEditor(floors:floors,links:$stairLinks) } }
            Section("Technik architectural evidence") {
                ForEach(entries.filter { $0.reference.kind == .technicalRoom }) { entry in
                    NavigationLink(entry.title) { EnvelopeReviewView(entry:entry) }
                }
            }
            Section {
                Button("Accept project layout") { save() }.disabled(floors.isEmpty || loading)
                if let revision = journal?.current { NavigationLink("Preview drawing sheets") { ProjectSheetPreview(revision:revision,projectName:projectName) } }
                if let revision = journal?.current { NavigationLink("Building 3D model") { ProjectBuildingModelView(revision:revision) } }
                if journal?.history.isEmpty == false { Button("Undo last layout change") { undo() } }
            }
        }.navigationTitle("Project layouts")
            .task { do {
                journal = try ProjectLayoutStore.read(root:root,projectID:projectID)
                floors = journal?.current.floors ?? [];stairLinks = journal?.current.stairLinks ?? []
                let available = Set(sources.map(\.reference))
                // Unaccepted proposals are visible on reopen; accepted revisions
                // never change until the existing explicit Accept action.
                floors += try ProjectLayoutDraftStore.read(root:root,projectID:projectID).filter { draft in
                    !floors.contains(where:{ accepted in accepted.id == draft.id || (!Set(accepted.sources).isDisjoint(with:draft.sources) && Set(accepted.house.stories.map(\.index)) == Set(draft.house.stories.map(\.index))) }) && draft.sources.allSatisfy { available.contains($0) }
                }
            } catch { self.error = error.localizedDescription } }
            .sheet(isPresented:Binding(get:{ selected != nil },set:{ if !$0 { selected = nil } })) {
                if let floor = floors.first(where:{ $0.id == selected }) {
                    let align = (UserDefaults.standard.object(forKey:"plan.align."+floor.id.uuidString) as? Double).flatMap { $0.isFinite ? $0 : nil } ?? 0
                    let alignedHouse = abs(align) > 1e-6 ? RoomFeatureAlignment.rotatedPreview(floor.architecturalHouse,radians:align) : floor.architecturalHouse
                    let transform = Transform2D(translation:.zero,rotation:align)
                    let alignedFeatures = abs(align) > 1e-6 ? (floor.architecturalFeatures ?? []).map { var f = $0;f.footprint = f.footprint.map(transform.apply);return f } : (floor.architecturalFeatures ?? [])
                    let alignedWindows = abs(align) > 1e-6 ? (floor.inclinedOpenings ?? []).map { var w = $0;w.corners = w.corners.map { let p = transform.apply(.init(x:$0.x,y:-$0.z));return .init(x:p.x,y:$0.y,z:-p.y) };return w } : (floor.inclinedOpenings ?? [])
                    NavigationStack {
                        Plan2DView(house:alignedHouse,architecturalFeatures:alignedFeatures,roofWindows:alignedWindows,layoutRotationRadians:align,northKey:floor.id.uuidString,
                            onEditDimension:{ roomID,elementID in selectedDimension = .init(roomID:roomID,elementID:elementID) })
                            .navigationTitle(floor.name)
                            .navigationDestination(item:$selectedDimension) { target in
                                if let index = floors.firstIndex(where:{$0.id == floor.id}) {
                                    ElementMeasurementEntryView(floor:$floors[index],context:.init(root:root,projectID:projectID,onRescanRoom:onRescanRoom),
                                        roomID:target.roomID,initialElementID:target.elementID)
                                }
                            }
                    }
                }
            }
            .onChange(of:selected) { _,_ in selectedDimension = nil }
            .sheet(item:$alignment) { request in
                if let floor = floors.first(where:{ $0.id == request.floorID }) {
                    RoomAlignmentView(candidate:request.house,floor:floor,reference:request.reference) { assembled in
                        guard let index = floors.firstIndex(where:{$0.id == assembled.id}),floors[index] == floor else { throw ProjectLayoutStore.Failure.stale }
                        floors[index] = assembled
                    }
                }
            }
            .alert("Layout error",isPresented:Binding(get:{ error != nil },set:{ if !$0 { error = nil } })) { Button("OK") { error = nil } } message:{ Text(error ?? "") }
    }
    private func prepareAlignment(_ entry:ProjectLibraryEntry,floorID:UUID) async {
        loading = true;defer { loading = false }
        do {
            let house = try await BackgroundWork.run { entry.reference.kind == .house ? try HousePackage.readHouse(from:entry.url) : House(room:try RoomPackage.readPlan(from:entry.url)) }
            guard house.stories.count == 1 else { error = "Select a single-floor capture for feature matching.";return }
            alignment = AlignmentRequest(house:house,reference:entry.reference,floorID:floorID)
        } catch { self.error = error.localizedDescription }
    }
    private func add(_ entry:ProjectLibraryEntry) async {
        loading = true;defer { loading = false }
        do {
            let house = try await BackgroundWork.run { entry.reference.kind == .house ? try HousePackage.readHouse(from:entry.url) : House(room:try RoomPackage.readPlan(from:entry.url)) }
            guard !floors.contains(where:{ $0.sources.contains(entry.reference) }) else { return }
            for story in house.stories {
                let id = UUID(),order = (floors.map(\.order).max() ?? -1)+1
                let floorHouse = House(id:house.id,name:entry.title,stories:[story])
                floors.append(.init(id:id,name:entry.title+" — "+String(story.index),order:order,elevation:story.floorElevation,house:floorHouse,sources:[entry.reference]))
            }
        } catch { self.error = error.localizedDescription }
    }
    private func save() {
        do {
            var next = ProjectLayoutRevision(projectID:projectID,revision:(journal?.current.revision ?? 0)+1,floors:floors,unresolved:floors.filter { $0.elevation == nil }.map { $0.name+": elevation unknown" })
            let retained = Set(floors.map(\.id))
            next.stairLinks = stairLinks.filter { retained.contains($0.lowerFloorID) && retained.contains($0.upperFloorID) }
            journal = try ProjectLayoutStore.apply(next,expectedRevision:journal?.current.revision,root:root)
        } catch { self.error = error.localizedDescription }
    }
    private func undo() {
        do {
            guard let revision = journal?.current.revision else { return }
            journal = try ProjectLayoutStore.undo(root:root,projectID:projectID,expectedRevision:revision)
            floors = journal?.current.floors ?? [];stairLinks = journal?.current.stairLinks ?? []
        } catch { self.error = error.localizedDescription }
    }
}


struct RoomObservationSelectionView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var joinFirst:UUID?
    @State private var joinSecond:UUID?
    @State private var joinName = ""
    private var joinPreview:ProjectLayoutRevision.Floor? {
        guard let joinFirst,let joinSecond else { return nil }
        return try? AdjustedRoomBoundaries.joining(joinFirst,joinSecond,name:joinName,in:floor)
    }
    var body:some View {
        List {
            Section {
                Text("Overlapping scans can be different observations of the same room. Compare them before choosing. Alternatives retain their original geometry and source references, but are omitted from accepted layout geometry and totals.").font(.caption)
            }
            ForEach(floor.overlappingObservations) { overlap in
                Section("Possible repeated observation") {
                    Text("Overlap: \(Int((overlap.fraction*100).rounded()))%")
                    Plan2DView(house:House(name:floor.name,stories:[.init(index:0,rooms:[overlap.first,overlap.second])])).frame(height:260)
                    Button("Use "+overlap.first.name+" · "+String(overlap.first.id.uuidString.prefix(8))) { markAlternative(overlap.second.id) }
                    Button("Use "+overlap.second.name+" · "+String(overlap.second.id.uuidString.prefix(8))) { markAlternative(overlap.first.id) }
                }
            }
            Section("Join adjacent rooms") {
                Text("Only touching observed boundaries can join. Walls, doors, photos and measurements remain associated with their original observations. Mark a confirmed overhead beam separately to remove it from walking-height walls.").font(.caption)
                Picker("First room",selection:$joinFirst) {
                    Text("Choose room").tag(Optional<UUID>.none)
                    ForEach(floor.observationHouse.allRooms.filter {$0.joinedFromRoomIDs == nil}) { room in Text(room.name+" · "+String(room.id.uuidString.prefix(8))).tag(Optional(room.id)) }
                }
                Picker("Second room",selection:$joinSecond) {
                    Text("Choose room").tag(Optional<UUID>.none)
                    ForEach(floor.observationHouse.allRooms.filter {$0.joinedFromRoomIDs == nil}) { room in Text(room.name+" · "+String(room.id.uuidString.prefix(8))).tag(Optional(room.id)) }
                }
                TextField("Joined room name",text:$joinName)
                if let preview = joinPreview {
                    Plan2DView(house:preview.architecturalHouse).frame(height:300)
                    Button("Apply room join to draft") { floor = preview;joinFirst = nil;joinSecond = nil;joinName = "" }
                } else if joinFirst != nil && joinSecond != nil { Text("Rooms must have a supported shared boundary. Gaps and overlapping observations cannot be joined here.").font(.caption).foregroundStyle(.secondary) }
                ForEach(floor.observationHouse.allRooms.filter {$0.joinedFromRoomIDs != nil}) { room in
                    Button("Undo join: "+room.name) { floor = AdjustedRoomBoundaries.undoJoin(room.id,in:floor) }
                }
            }
            Section("Retained alternative observations") {
                ForEach(floor.house.allRooms.filter { (floor.alternativeRoomIDs ?? []).contains($0.id) }) { room in
                    Button("Restore "+room.name+" · "+String(room.id.uuidString.prefix(8))) {
                        if let joined = floor.observationHouse.allRooms.first(where:{($0.joinedFromRoomIDs ?? []).contains(room.id)}) { floor = AdjustedRoomBoundaries.undoJoin(joined.id,in:floor) }
                        else { floor.alternativeRoomIDs?.removeAll { $0 == room.id } }
                    }
                }
            }
        }.navigationTitle("Room observations")
    }
    private func markAlternative(_ id:UUID) {
        guard !(floor.alternativeRoomIDs ?? []).contains(id),floor.observationHouse.allRooms.count > 1 else { return }
        floor.alternativeRoomIDs = (floor.alternativeRoomIDs ?? [])+[id]
    }
}
