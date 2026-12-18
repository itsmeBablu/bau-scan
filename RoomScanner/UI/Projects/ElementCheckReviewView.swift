import SwiftUI

/// A saved-snapshot review. No capture session or live-to-saved ID mapping.
struct ElementCheckReviewView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    var allowsMeasurements = true
    struct Context { var root:URL;var projectID:UUID;var onRescanRoom:(() -> Void)? = nil }
    var context:Context?
    @State private var settings = ElementCheckEngine.Settings()
    @State private var flags:[ElementCheckEngine.Flag] = []
    @State private var request = UUID()
    @State private var checking = false
    @Environment(\.locale) private var locale
    var body:some View {
        List {
            Section {
                Text("Review suggestions only. Original scans are retained. Device validation pending.").font(.caption)
                if checking { ProgressView() }
                if !checking && flags.isEmpty { Text("No flags from these checks; this does not certify completeness or accuracy.").font(.caption) }
                if let context {
                    NavigationLink("Saved review history") { ElementReviewHistoryView(floor:floor,context:context) }
                    NavigationLink("Record measurement evidence") { ElementMeasurementRoomListView(floor:$floor,context:context,allowsApplying:allowsMeasurements) }
                    NavigationLink("Saved measurement evidence") { ElementMeasurementHistoryView(floor:$floor,context:context,allowsApplying:allowsMeasurements) }
#if os(iOS)
                    if allowsMeasurements { NavigationLink("Tap measurement") { TapMeasurementView(floor:floor,context:context) } }
#endif
                }
            }
            ForEach(flags) { flag in
                NavigationLink {
                    ElementCheckDetailView(floor:$floor,flag:flag,allowsMeasurements:allowsMeasurements,context:context)
                } label: {
                    VStack(alignment:.leading) {
                        Text(AppLanguage.text(flag.reason.title,locale:locale))
                        Text(floor.observationHouse.allRooms.first(where:{$0.id == flag.roomID})?.name ?? flag.roomID.uuidString).font(.caption)
                    }
                }
            }
            Section("Review ranges in metres") {
                range("Door width",$settings.doorWidth)
                range("Door height",$settings.doorHeight)
                range("Window width",$settings.windowWidth)
                range("Window height",$settings.windowHeight)
                range("Wall-height surrogate",$settings.ceilingHeight)
                TextField("Registration residual threshold",value:$settings.registrationResidual,format:.number)
                Text("Ranges apply to this review only. They are screening thresholds, not standards or accuracy bounds.").font(.caption)
                Button("Run checks again") { request = UUID() }
            }
        }.navigationTitle("Element checks")
            .onChange(of:floor) { _,_ in request = UUID() }
            .task(id:request) {
                checking = true;flags = []
                let snapshot = floor,ranges = settings
                do {
                    let result = try await BackgroundWork.run { ElementCheckEngine.flags(snapshot,settings:ranges) }
                    guard !Task.isCancelled,floor == snapshot else { return }
                    flags = result;checking = false
                } catch { if !Task.isCancelled { checking = false } }
            }
    }
    private func range(_ title:String,_ binding:Binding<ElementCheckEngine.Range>) -> some View {
        VStack(alignment:.leading) {
            Text(AppLanguage.text(title,locale:locale))
            HStack {
                TextField("Minimum",value:binding.minimum,format:.number)
                TextField("Maximum",value:binding.maximum,format:.number)
            }
        }
    }
}

private struct ElementReviewHistoryView:View {
    let floor:ProjectLayoutRevision.Floor
    let context:ElementCheckReviewView.Context
    @State private var document:ElementReview.Document?
    @State private var notes:[ARNote] = []
    @State private var failed = false
    @State private var reload = UUID()
    @Environment(\.locale) private var locale
    var body:some View {
        List {
            Text("Review history is retained even when a flag disappears. Historical associations do not update geometry.").font(.caption)
            if let document {
                ForEach(document.events) { event in
                    if let snapshot = document.snapshots.first(where:{$0.id == event.snapshotID}) {
                        NavigationLink {
                            List {
                                Plan2DView(house:House(room:snapshot.room),highlightedWallIDs:Set(event.elementID.map { [$0] } ?? []),highlightedOpeningIDs:Set(event.elementID.map { [$0] } ?? [])).frame(height:350)
                                Text(event.note)
                                ElementLinkedNoteRows(ids:event.noteIDs,notes:notes)
                                Text(AppLanguage.text(event.status.title,locale:locale))
                                Text(event.roomID.uuidString).font(.caption)
                                Text(event.createdAt,format:.dateTime)
                                Text(ElementReview.mapping(event,in:document,to:floor) == .exactSavedID ? "Exact saved snapshot" : "Historical or unresolved association; do not apply as a measurement")
                            }.navigationTitle("Saved review history")
                        } label: {
                            VStack(alignment:.leading) { Text(snapshot.room.name);Text(event.note).lineLimit(2);Text(event.createdAt,format:.dateTime).font(.caption) }
                        }
                    }
                }
            } else if failed { Text("Review storage error") }
            else { ProgressView() }
            Button("Reload review history") { reload = UUID() }
        }.navigationTitle("Saved review history")
            .task(id:reload) {
                failed = false
                do {
                    let result = try await BackgroundWork.run {
                        (try ElementReviewStore.read(root:context.root,projectID:context.projectID),try ARNoteStore.index(root:context.root,projectID:context.projectID).notes)
                    }
                    guard !Task.isCancelled else { return }
                    document = result.0;notes = result.1
                }
                catch { if !Task.isCancelled { failed = true } }
            }
    }
}

private struct ElementLinkedNoteRows:View {
    let ids:[UUID]
    let notes:[ARNote]
    var body:some View {
        ForEach(ids,id:\.self) { id in
            if let linked = notes.first(where:{$0.id == id}) {
                Text(String(linked.number)+" · "+linked.text).font(.caption)
            } else {
                Text("Linked note unavailable; reference retained").font(.caption)
                Text(id.uuidString).font(.caption).textSelection(.enabled)
            }
        }
    }
}

private struct ElementCheckDetailView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    let flag:ElementCheckEngine.Flag
    let allowsMeasurements:Bool
    let context:ElementCheckReviewView.Context?
    @State private var document:ElementReview.Document?
    @State private var note = ""
    @State private var availableNotes:[ARNote] = []
    @State private var linkedNoteIDs:Set<UUID> = []
    @State private var noteSearch = ""
    @State private var status = ElementReview.Status.noted
    @State private var busy = false
    @State private var error:String?
    @State private var reload = UUID()
    @State private var confirmingRescan = false
    @Environment(\.locale) private var locale
    var body:some View {
        List {
            if let room = floor.observationHouse.allRooms.first(where:{$0.id == flag.roomID}) {
                Plan2DView(house:House(room:room),highlightedWallIDs:flag.wallIDs,highlightedOpeningIDs:Set(flag.elementID.map { [$0] } ?? [])).frame(height:350)
                Text(room.name)
                Text(flag.elementID?.uuidString ?? flag.roomID.uuidString).font(.caption).textSelection(.enabled)
                if let value = flag.value { Text("Observed value: \(value,format:.number.precision(.fractionLength(3))) m") }
                if let confidence = flag.confidence { Text(AppLanguage.text("Saved confidence",locale:locale)+": "+confidence.rawValue) }
                else { Text("Saved confidence unavailable") }
                Text(AppLanguage.text(flag.method,locale:locale)).font(.caption)
                if allowsMeasurements,!flag.wallIDs.isEmpty {
                    NavigationLink("Enter laser wall length") {
                        WallMeasurementEditor(floor:$floor,initialWallID:flag.wallIDs.sorted(by:{$0.uuidString < $1.uuidString}).first)
                    }
                    Text("Choose the host wall when reviewing an opening. A wall length is not an opening dimension.").font(.caption)
                }
                if let context {
                    NavigationLink("Record measurement evidence") {
                        ElementMeasurementEntryView(floor:$floor,context:context,roomID:room.id,initialElementID:flag.elementID,initialQuantity:measurementQuantity,allowsApplying:allowsMeasurements)
                    }
                }
                if context?.onRescanRoom != nil {
                    Button("Rescan room") { confirmingRescan = true }.disabled(busy)
                }
#if os(iOS)
                if allowsMeasurements,let context {
                    NavigationLink("Tap measurement") { TapMeasurementView(floor:floor,context:context) }
                    Text("These readings are not linked to a saved wall or opening and cannot change the layout. Physical accuracy is unknown.").font(.caption)
                }
#endif
                if !allowsMeasurements { Text("Open Project layouts to record locked field measurements in a reviewable layout draft.").font(.caption) }
                if context != nil {
                    Section("Review note") {
                        TextField("Note",text:$note,axis:.vertical).disabled(busy)
                        DisclosureGroup("Link existing project notes") {
                            Text("Select context manually. Linking a note does not verify its position or turn it into a measurement.").font(.caption)
                            Text("Linked notes show their current text. Review history retains the reference.").font(.caption)
                            TextField("Search project notes",text:$noteSearch)
                            Button("Clear linked notes") { linkedNoteIDs = [] }.disabled(busy || linkedNoteIDs.isEmpty)
                            Text("Up to 100 matching notes are shown. Search to narrow the list.").font(.caption)
                            ForEach(Array(availableNotes.filter {noteSearch.isEmpty || $0.text.localizedCaseInsensitiveContains(noteSearch) || String($0.number).contains(noteSearch)}.prefix(100))) { item in
                                Toggle(isOn:Binding(get:{linkedNoteIDs.contains(item.id)},set:{ selected in
                                    if selected { linkedNoteIDs.insert(item.id) } else { linkedNoteIDs.remove(item.id) }
                                })) { Text(String(item.number)+" · "+String(item.text.prefix(120))) }
                                .disabled(busy || (!linkedNoteIDs.contains(item.id) && linkedNoteIDs.count >= 100))
                            }
                        }
                        Picker("Review status",selection:$status) {
                            Text("Noted").tag(ElementReview.Status.noted)
                            Text("Needs measurement").tag(ElementReview.Status.needsMeasurement)
                            Text("Reviewed by user; accuracy not certified").tag(ElementReview.Status.reviewedByUser)
                        }.disabled(busy)
                        Button("Save review note") { saveNote() }.disabled(busy || document == nil || note.utf8.count > 16_000)
                        Button("Reload review history") { reload = UUID() }.disabled(busy)
                        if busy { ProgressView() }
                        if let document {
                            ForEach(document.events.filter {$0.roomID == flag.roomID && $0.elementID == flag.elementID}) { event in
                                VStack(alignment:.leading) {
                                    Text(event.note)
                                    ElementLinkedNoteRows(ids:event.noteIDs,notes:availableNotes)
                                    Text(AppLanguage.text(event.status.title,locale:locale))
                                    Text(event.createdAt,format:.dateTime).font(.caption)
                                    Text(ElementReview.mapping(event,in:document,to:floor) == .exactSavedID ? "Exact saved snapshot" : "Historical or unresolved association; do not apply as a measurement").font(.caption)
                                }
                            }
                        }
                    }
                }
            } else { Text("The saved element is no longer in this draft. Run checks again.") }
        }.navigationTitle(AppLanguage.text(flag.reason.title,locale:locale))
            .confirmationDialog("Start a separate room scan?",isPresented:$confirmingRescan,titleVisibility:.visible) {
                Button("Start new room scan") { context?.onRescanRoom?() }
                Button("Cancel",role:.cancel) {}
            } message: {
                Text("The original scan and this layout draft are retained. The new scan is saved separately in this project. Match or choose observations in Project layouts before accepting changes.")
            }
            .task(id:reload) {
                guard let context else { return }
                let sources = floor.sources
                do {
                    let result = try await BackgroundWork.run {
                        (try ElementReviewStore.read(root:context.root,projectID:context.projectID),try ARNoteStore.index(root:context.root,projectID:context.projectID).notes.filter {sources.contains($0.reference)})
                    }
                    guard !Task.isCancelled else { return }
                    document = result.0;availableNotes = result.1
                }
                catch { if !Task.isCancelled { self.error = error.localizedDescription } }
            }
            .alert("Review storage error",isPresented:Binding(get:{error != nil},set:{if !$0 {error = nil}})) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
    }
    private var measurementQuantity:ElementMeasurement.Quantity? {
        switch flag.reason {
        case .openingHeight:return .openingHeight
        case .openingWidth:return .openingWidth
        case .heightSurrogate:return .clearCeilingHeight
        default:return nil
        }
    }
    private func saveNote() {
        guard let context,let document,!busy else { return }
        let snapshot = floor,roomID = flag.roomID,elementID = flag.elementID,text = note,selectedStatus = status
        let links = linkedNoteIDs.sorted {$0.uuidString < $1.uuidString}
        busy = true
        Task {
            defer { busy = false }
            do {
                self.document = try await BackgroundWork.run {
                    try ElementReviewStore.append(root:context.root,projectID:context.projectID,expectedRevision:document.revision,floor:snapshot,roomID:roomID,elementID:elementID,status:selectedStatus,note:text,noteIDs:links)
                }
                note = "";linkedNoteIDs = []
            } catch { self.error = error.localizedDescription }
        }
    }
}

/// Final save precedes review. Continuous multi-room capture is never interrupted.
struct SavedElementCheckReview:View {
    let house:House
    var reveals: OpeningRevealReview.Summary? = nil
    @AppStorage("measurementUnit") private var appUnit: MeasurementUnit = .both
    @Environment(\.projectPreferences) private var preferences
    @Environment(\.locale) private var locale
    let done:() -> Void
    var body:some View {
        NavigationStack {
            List {
                Text("Scan saved. Review each floor; checks do not change the original.")
                if let reveals, !reveals.entries.isEmpty {
                    Section("Wall thickness at openings") {
                        ForEach(house.allRooms) { room in
                            ForEach(Array(room.openings.enumerated()), id: \.element.id) { index, opening in
                                if let result = reveals.value(for: opening.id, in: room) {
                                    VStack(alignment: .leading) {
                                        Text(RoomNaming.displayName(room.name, label: room.label, locale: locale)
                                             + " · " + AppLanguage.text(opening.kind == .door ? "opening.door" : "opening.window", locale: locale)
                                             + " #"+String(index + 1))
                                        RevealMeasurementRow(result: result, unit: ProjectPreferenceResolution.unit(preferences, appDefault: appUnit))
                                    }
                                }
                            }
                        }
                    }
                }
                ForEach(Array(house.stories.enumerated()),id:\.offset) { _,story in
                    let floor = ProjectLayoutRevision.Floor(id:story.rooms.first?.id ?? house.id,name:house.name,order:story.index,elevation:story.floorElevation,house:House(name:house.name,stories:[story]),sources:[])
                    NavigationLink(String(story.index)) { ElementCheckReviewView(floor:.constant(floor),allowsMeasurements:false) }
                }
            }.navigationTitle("Element checks")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done",action:done) } }
        }
    }
}
