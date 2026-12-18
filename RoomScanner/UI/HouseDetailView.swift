import SwiftUI
import ImageIO

/// House detail view: story picker, 2D Plan / 3D Viewer / Measurements tabs,
/// export (⌘E), renamable title.
/// The 3D viewer stacks the selected stories.
struct HouseDetailView: View {
    @Environment(RoomStore.self) private var store
    let record: HouseRecord
    var displayName: String? = nil
    @State private var house: House?
    @State private var acceptedLayout:ProjectLayoutRevision.Floor?
    @State private var loadError: String?
    @State private var actionError: String?
    @State private var tab: Tab = .plan
    @State private var storyIndex: Int?
    @State private var selectedInitialStory = false
    @State private var renaming = false
    @State private var renamedTitle: String?
    @State private var exporting = false
    @State private var adjustingPlan = false
    @State private var showingRadiators = false
    @State private var showingStudio = false
    @State private var showingVoiceNotes = false
    @State private var radiatorError: String?
    @State private var radiators: [HouseRadiator] = []
    @State private var newName = ""
    @State private var roomToRename: FloorPlan?
    @State private var newRoomName = ""
    @State private var renameError: String?
    @State private var viewerState = ViewerState()
    @State private var observedRecovery:CaptureObservationRecovery.Report?
    @State private var planAlignRadians = 0.0

    typealias Tab = ScanDetailTab

    private var currentRecord: HouseRecord { store.houseRecords.first { $0.id == record.id } ?? record }
    private var effectiveTitle: String { renamedTitle ?? displayName ?? currentRecord.name }
    private func renderedHouse(_ house:House) -> House {
        guard var floor = acceptedLayout,floor.house.id == house.id else { return house }
        floor.house = house
        return floor.architecturalHouse
    }
    private func namedExportSubject(for house: House) -> ExportSubject {
        var namedHouse = renderedHouse(house)
        namedHouse.name = effectiveTitle
        var subject = ExportSubject(record: currentRecord, house: namedHouse, packageURL: store.packageURL(for: currentRecord))
        subject.name = effectiveTitle
        return subject
    }

    var body: some View {
        Group {
            if let house {
                content(renderedHouse(house))
            } else if let loadError {
                ContentUnavailableView(loadError, systemImage: "exclamationmark.triangle")
            } else {
                ProgressView()
            }
        }
        .safeAreaInset(edge:.top) { if currentRecord.incomplete == true { Text("Partial scan · not fully scanned").font(.caption).padding(8).frame(maxWidth:.infinity).dsMaterial() } }
        .navigationTitle(effectiveTitle)
        .scanWorkspaceFocus()
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ScanDetailToolbar(ready:house != nil,export:{ exporting = true },
                              design:{ viewerState.mode = .threeD; showingStudio = true },
                              rename:{ newName = effectiveTitle; renaming = true },
                              radiators:{ viewerState.mode = .threeD; showingRadiators = true },
                              adjustPlan:{ adjustingPlan = true },
                              observedRecoveryApplied:observedRecovery?.surfaces.isEmpty == false ? observedRecovery?.applied : nil,
                              toggleObservedRecovery:toggleObservedRecovery)
        }
        .sheet(isPresented: $showingVoiceNotes) {
            ScanVoiceNotesSheet(reference: .init(kind: .house,itemID: record.id,library: store.isCloud ? "icloud" : "local"),location: store.location)
        }
        .sheet(isPresented:$adjustingPlan,onDismiss:{
            if let house { planAlignRadians = UserDefaults.standard.double(forKey:"plan.align."+house.id.uuidString) }
        }) {
            if let house { AdjustPlanView(house:house,storyIndex:storyIndex,packageURL:store.packageURL(for:currentRecord),onApplied:load) }
        }
        .sheet(isPresented: $exporting) {
            if let house { ExportSheet(subject: namedExportSubject(for: house)).environment(store) }
        }
        .sheet(isPresented: $showingRadiators,onDismiss: { load() }) {
            if let house {
                HouseRadiatorListView(house: house, packageURL: store.packageURL(for: currentRecord))
            }
        }
        .studioPresentation(isPresented: $showingStudio) {
            if let house {
                let seed: SceneEditDocument = {
                    var value = SceneEditDocument.seed(house: renderedHouse(house),source: .house,id: currentRecord.id,scans: (try? HousePackage.readStructure(from: store.packageURL(for: currentRecord)))?.rooms ?? [])
                    value.includeRadiators(radiators); return value
                }()
                NavigationStack { StudioProjectView(seed: seed,storageRoot: store.location.documentsURL) }
            }
        }
        .alert("detail.rename", isPresented: $renaming) {
            TextField("detail.rename.placeholder", text: $newName)
            Button("common.ok") { rename() }
            Button("common.cancel", role: .cancel) {}
        }
        .alert("Rename room",isPresented: Binding(get: { roomToRename != nil },set: { if !$0 { roomToRename = nil } })) {
            TextField("Room name",text: $newRoomName)
            Button("Save") { renameRoom() }.disabled(newRoomName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || newRoomName.count > 120)
            Button("Cancel",role: .cancel) { roomToRename = nil }
        }
        .alert("Unable to rename room",isPresented: Binding(get: { renameError != nil },set: { if !$0 { renameError = nil } })) { Button("OK") { renameError = nil } } message: { Text(renameError ?? "") }
        .task(id: record.id) {
            do { try await HouseCaptureObservationStore.recoverAvailable(id:record.id,in:store.packageURL(for:currentRecord)) }
            catch is CancellationError { return }
            catch { actionError = error.localizedDescription }
            guard !Task.isCancelled else { return }; load()
        }
        .alert("Error",isPresented:Binding(get:{ actionError != nil },set:{ if !$0 { actionError = nil } })) {
            Button("OK") { actionError = nil }
        } message: { Text(actionError ?? "") }
    }

    /// House filtered to selected story (2D plan, measurements); `nil` = all stories.
    private func shown(_ house: House) -> House {
        guard let storyIndex, let story = house.stories.first(where: { $0.index == storyIndex }) else { return house }
        return House(id: house.id, name: house.name, stories: [story])
    }

    @ViewBuilder private func content(_ house: House) -> some View {
        VStack(spacing: 0) {
            if let radiatorError {
                Label(radiatorError, systemImage: "exclamationmark.triangle")
                    .font(.caption)
            }
            if observedRecovery?.applied == true {
                Text("Includes recovered capture observations").font(.caption).foregroundStyle(.secondary).padding(.vertical,4)
            }
            VStack(spacing: 8) {
                ScanDetailTabPicker(selection:$tab)
                if house.stories.count > 1 {
                    HStack {
                        Text("house.story").font(.subheadline).foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Picker("house.story", selection: $storyIndex) {
                            Text("house.story.all").tag(Int?.none)
                            ForEach(house.stories, id: \.index) { story in
                                Text(StoryNaming.localizedName(for: story.index)).tag(Int?.some(story.index))
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("house.storyPicker")
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            switch tab {
            case .plan:
                let aligned = RoomFeatureAlignment.rotatedPreview(shown(house), radians: planAlignRadians)
                #if os(macOS)
                Plan2DView(house: aligned, evidenceHouse: self.house ?? house, packageURL: store.packageURL(for: currentRecord), layoutRotationRadians: planAlignRadians, northKey: house.id.uuidString,dimensionEditingHouse:self.house ?? house,onMeasurementsChanged:load)
                    .onDrag { DragExportProvider.provider(subject: namedExportSubject(for: shown(house)), format: .pdf) }
                    .help("mac.dragHint")
                #else
                Plan2DView(house: aligned, evidenceHouse: self.house ?? house, packageURL: store.packageURL(for: currentRecord), layoutRotationRadians: planAlignRadians, northKey: house.id.uuidString,dimensionEditingHouse:self.house ?? house,onMeasurementsChanged:load)
                #endif
            case .viewer:
                VStack(spacing: 0) {
                    ViewerView(house: shown(house), evidenceHouse: self.house ?? house, state: viewerState, radiators: radiators,photoPackageURL:store.packageURL(for:currentRecord))
                    ViewerControls(state: viewerState, usdzURL: HousePackage.usdzURL(in: store.packageURL(for: currentRecord)),onVoiceNote: { showingVoiceNotes = true })
                }
            case .measures: HouseMeasuresView(house: shown(house), reveals: acceptedLayout == nil && store.latestRevealSummary?.captureID == currentRecord.id ? store.latestRevealSummary : nil, originalPackage: acceptedLayout == nil && observedRecovery?.applied != true ? store.packageURL(for: currentRecord) : nil, onRename: { room in
                newRoomName = room.name; roomToRename = room
            })
            case .photos:
                HousePhotosTabView(house: shown(house), packageURL: store.packageURL(for: currentRecord), evidenceHouse: house)
            }
        }
        #if os(macOS)
        .background {
            Group {
                ScanDetailKeyboardShortcuts(selection:$tab)
                Button("") { stepStory(-1) }.keyboardShortcut("[", modifiers: [])
                Button("") { stepStory(1) }.keyboardShortcut("]", modifiers: [])
                Button("") { viewerState.resetToken += 1 }.keyboardShortcut("0", modifiers: .command)
            }
            .opacity(0)
            .allowsHitTesting(false)
        }
        #endif
    }

    private func stepStory(_ delta: Int) {
        guard let house, house.stories.count > 1 else { return }
        let sorted = house.stories.sorted { $0.index < $1.index }
        if let current = storyIndex, let idx = sorted.firstIndex(where: { $0.index == current }) {
            let nextIdx = idx + delta
            if nextIdx < 0 {
                storyIndex = nil
            } else if nextIdx < sorted.count {
                storyIndex = sorted[nextIdx].index
            }
        } else {
            if delta > 0 {
                storyIndex = sorted.first?.index
            } else {
                storyIndex = sorted.last?.index
            }
        }
    }

    private func toggleObservedRecovery() {
        guard let report = observedRecovery else { return }
        do {
            try HouseCaptureObservationStore.setApplied(!report.applied,in:store.packageURL(for:currentRecord))
            load()
        } catch { actionError = error.localizedDescription }
    }
    private func load() {
        do {
            var h = try store.house(for: currentRecord)
            if h.stories.count > 1, h.stories.contains(where: { $0.floorElevation == nil }),
               let structure = try? HousePackage.readStructure(from: store.packageURL(for: currentRecord)) {
                h.recoverStoryElevations(from: structure.rooms)
            }
            acceptedLayout = try ProjectLayoutStore.read(root:store.packageURL(for:currentRecord),projectID:h.id)?.current.floors.first
            house = h
            planAlignRadians = UserDefaults.standard.double(forKey: "plan.align." + h.id.uuidString)
            observedRecovery = try HouseCaptureObservationStore.read(in:store.packageURL(for:currentRecord))
            do {
                radiators = try HousePackage.readRadiators(from: store.packageURL(for: currentRecord))?.radiators ?? []
                radiatorError = nil
            } catch {
                radiators = []
                radiatorError = AppLanguage.text("Radiator survey") + " · " + error.localizedDescription
            }
            // Start a multi-level plan on one physical floor. Explicit All selection
            // remains available and survives subsequent reloads/renames.
            if !selectedInitialStory {
                storyIndex = h.stories.map(\.index).min(); selectedInitialStory = true
            } else if let storyIndex, !h.stories.contains(where: { $0.index == storyIndex }) { self.storyIndex = h.stories.map(\.index).min() }
        } catch { loadError = error.localizedDescription }
    }

    private func renameRoom() {
        guard let room = roomToRename else { return }
        do { try store.renameRoom(in: currentRecord,roomID: room.id,to: newRoomName); roomToRename = nil; load() }
        catch { roomToRename = nil; renameError = error.localizedDescription }
    }

    private func rename() {
        do {
            try store.rename(.house(currentRecord), to: newName)
            let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { renamedTitle = trimmed }
            load()
        } catch { actionError = error.localizedDescription }
    }
}

/// House measurements: overall totals followed by a section per story and room.
struct HouseMeasuresView: View {
    let house: House
    var reveals: OpeningRevealReview.Summary? = nil
    var originalPackage: URL? = nil
    @State private var review: NativeWallFaceReview.Capture?
    var onRename: ((FloorPlan) -> Void)? = nil
    @AppStorage("measurementUnit") private var appUnit: MeasurementUnit = .both
    @Environment(\.projectPreferences) private var projectPreferences
    @Environment(\.locale) private var locale
    private var unit:MeasurementUnit { ProjectPreferenceResolution.unit(projectPreferences,appDefault:appUnit) }

    var body: some View {
        let hm = HouseMeasurements(house: house)
        let check = review.map { NativeWallFaceReview.reconciled($0, for: house, reveals: reveals) }
        List {
            // House area is the union of rooms on the same story: it is smaller
            // than the sum of rooms below because adjoining rooms share walls.
            // Explanatory note clarifies the difference between union and arithmetic sum.
            Section("measures.summary") {
                Text("Walls show length × height. Doors and windows show width × height. Verify critical dimensions with a laser or tape.").font(.footnote).foregroundStyle(.secondary)
                row(Text("house.area"), MeasurementFormat.squareMeters(hm.floorArea))
                row(Text("house.rooms"), "\(hm.roomCount)")
                row(Text("house.stories"), "\(hm.storyCount)")
                Text("house.area.footnote").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(house.stories, id: \.index) { story in
                Section(StoryNaming.localizedName(for: story.index)) {
                    ForEach(story.rooms) { room in
                        let m = RoomMeasurements(plan: room)
                        let areaText = m.floorArea > 0 && m.floorArea.isFinite ? MeasurementFormat.squareMeters(m.floorArea,locale:locale) : AppLanguage.text("Area unavailable",locale:locale)
                        if let onRename {
                            Button { onRename(room) } label: {
                                HStack {
                                    VStack(alignment: .leading,spacing: 4) {
                                        Text(RoomNaming.displayName(room.name,label:room.label,locale:locale)).foregroundStyle(.primary)
                                        Text("\(areaText) · \(MeasurementFormat.length(m.perimeter, unit:unit,locale:locale))").font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer(); Image(systemName: "pencil").foregroundStyle(.secondary)
                                }
                            }.buttonStyle(.plain).accessibilityLabel("Rename room: "+RoomNaming.displayName(room.name,label:room.label,locale:locale))
                        } else {
                            row(Text(RoomNaming.displayName(room.name,label:room.label,locale:locale)), "\(areaText) · \(MeasurementFormat.length(m.perimeter, unit:unit,locale:locale))")
                        }
                        ForEach(Array(m.walls.enumerated()),id:\.element.id) { index,wall in
                            WallMeasurementValueRow(index:index+1,wall:wall,unit:unit,reviewThickness:check?.estimates[wall.id],patch:reveals?.patch(for:wall.id,in:room))
                            if check?.conflicts.contains(wall.id) == true {
                                Label("Face readings disagree. Verify with a tape.", systemImage: "exclamationmark.triangle")
                                    .font(.caption).foregroundStyle(DS.ColorToken.warning.color)
                            }
                        }
                        ForEach(m.openings) { opening in
                            OpeningMeasurementValueRow(opening: opening, room: room, unit: unit, reveal: reveals?.value(for: opening.id, in: room))
                        }
                    }
                }
            }
        }
        .task(id: originalPackage) {
            review = nil
            guard let url = originalPackage else { return }
            let result = await Task.detached(priority: .utility) { () -> NativeWallFaceReview.Capture? in
                guard let original = try? HousePackage.readStructure(from: url) else { return nil }
                return try? NativeWallFaceReview.review(originalSharedFrame: original)
            }.value
            if !Task.isCancelled { review = result }
        }
    }

    private func row(_ title: Text, _ value: String) -> some View {
        #if os(macOS)
        DSMacMeasurementRow(title: title, value: value)
        #else
        HStack { title; Spacer(); Text(value).foregroundStyle(.secondary).monospacedDigit() }
        #endif
    }
}

/// House library row: first story thumbnail, rooms count, stories count, area.
struct HouseRow: View {
    @Environment(RoomStore.self) private var store
    let record: HouseRecord
    @State private var thumbnail: CGImage?

    var body: some View {
        #if os(macOS)
        DSMacLibraryRow(title: record.name,
                        detail: Text("house.row \(record.roomCount) \(record.storyCount) \(MeasurementFormat.squareMeters(record.areaM2))"),
                        symbol: "house", thumbnail: thumbnail)
            .task(id: record.id) { thumbnail = await loadThumbnail() }
        #else
        HStack(spacing: 12) {
            Group {
                if let thumbnail {
                    Image(decorative: thumbnail, scale: 1).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "house").font(.title2).foregroundStyle(.tint)
                }
            }
            .frame(width: 64, height: 64)
            .background(.quaternary)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.thumbnail))
            .task(id: record.id) { thumbnail = await loadThumbnail() }
            VStack(alignment: .leading, spacing: 2) {
                Text(record.name).font(.headline)
                Text("house.row \(record.roomCount) \(record.storyCount) \(MeasurementFormat.squareMeters(record.areaM2))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }.padding(.vertical,6)
        #endif
    }

    private func loadThumbnail() async -> CGImage? {
        let url = store.packageURL(for: record)
        if let f = HousePackage.thumbnailURL(in: url), let src = CGImageSourceCreateWithURL(f as CFURL, nil),
           let img = CGImageSourceCreateImageAtIndex(src, 0, nil) { return img }
        guard let house = try? store.house(for: record), let png = PlanRenderer.thumbnailPNG(for: house) else { return nil }
        try? HousePackage.writeThumbnail(png, in: url)
        guard let src = CGImageSourceCreateWithData(png as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }
}
