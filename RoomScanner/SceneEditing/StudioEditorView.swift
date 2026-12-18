import SwiftUI
import UniformTypeIdentifiers

private struct StudioFile: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data
    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct StudioProjectView: View {
    let seed: SceneEditDocument
    let storageRoot: URL
    @State private var notes:[ARNote] = []
    @State private var loaded: SceneEditDocument?
    @State private var scanColors = StudioScanPalette()
    @State private var photos: [SurveyPhotoImage] = []
    @State private var error: String?
    var body: some View {
        Group {
            if let loaded { StudioEditorView(document: loaded,scanColors: scanColors,storageURL: SceneEditStore.url(root: storageRoot,source: seed.source,id: seed.sourceID),photos:photos,notes:notes,notesRoot:ScanVoiceNoteLibrary.root) }
            else if let error { ContentUnavailableView("Could not open design",systemImage: "exclamationmark.triangle",description: Text(error)) }
            else { DWalkLoadingView(title:"Opening Studio…") }
        }
        .task(id:storageRoot.path+seed.source.rawValue+seed.sourceID.uuidString) {
            loaded = nil; error = nil; photos = []; notes = []
            let source = seed.source, id = seed.evidenceID(in: storageRoot), house = seed.shell, root = storageRoot
            let loadedPhotos = (try? await Task.detached { () throws -> [SurveyPhotoImage] in
                if source == .technical {
                    let url = root.appendingPathComponent("TechnicalRooms").appendingPathComponent(id.uuidString).appendingPathExtension("technicalroom")
                    return SurveyPhotoStore.images(technical:try TechnicalRoomPackage.read(from:url),studio:true)
                }
                let location = StorageLocation(kind:.local,documentsURL:root)
                let url = source == .house ? location.housesURL.appendingPathComponent(id.uuidString).appendingPathExtension(FileLayout.housePackageExtension) :
                    location.roomsURL.appendingPathComponent(id.uuidString).appendingPathExtension(FileLayout.packageExtension)
                return try SurveyPhotoStore.images(from:url,house:house)
            }.value) ?? []
            let loadedNotes = (try? await Task.detached { () throws -> [ARNote] in
                let kind:ProjectReference.Kind = source == .house ? .house : source == .room ? .room : .technicalRoom
                let reference = ScanVoiceNoteLibrary.reference(itemID:id,kind:kind,storageRoot:root)
                let values = try ScanVoiceNoteLibrary.notes(for:reference)
                guard !values.isEmpty else { return [] }
                if source == .technical {
                    let package = try TechnicalRoomPackage.read(from:root.appendingPathComponent("TechnicalRooms/"+id.uuidString+".technicalroom"))
                    return TechnicalMarkerSurface.registered(values, package: package, studio: true)
                }
                let location = StorageLocation(kind:.local,documentsURL:root)
                let url = source == .house ? location.housePackageURL(for:id) : location.packageURL(for:id)
                let scans = source == .house ? try HousePackage.readStructure(from:url)?.rooms ?? [] : try RoomPackage.readScan(from:url).map { [$0] } ?? []
                return ScanNoteRegistration.registered(values,house:house,scans:scans,singleRoom:source == .room)
            }.value) ?? []
            guard !Task.isCancelled else { return }
            do {
                let url = SceneEditStore.url(root: storageRoot,source: seed.source,id: seed.sourceID)
                let recent = StudioRecentColors.latest
                let (document, colors) = try await Task.detached { () throws -> (SceneEditDocument,StudioScanPalette) in
                    let saved = try SceneEditStore.read(url,source: seed.source,id: seed.sourceID)
                    var value = saved ?? seed
                    var colors = recent?.id == id ? recent?.palette ?? StudioScanPalette() : StudioScanPalette()
                    if value.originalScanID == nil, id != value.sourceID { value.originalScanID = id }
                    if value.source != .technical {
                        let location = StorageLocation(kind: .local,documentsURL: storageRoot)
                        if value.source == .house {
                            let package = location.housesURL.appendingPathComponent(id.uuidString).appendingPathExtension(FileLayout.housePackageExtension)
                            value.applyFurnitureShapes(StudioFurnitureShape.read(package:package,house:true))
                            let scans = (try? HousePackage.readStructure(from: package))?.rooms ?? []
                            colors.fillMissing(from: StudioScanPalette.fromPhotos(loadedPhotos, scans: scans))
                            value.recoverFloorRegions(scans:scans)
                            value.recoverObjectElevations(scans:scans)
                        } else if value.source == .room {
                            let package = location.roomsURL.appendingPathComponent(id.uuidString).appendingPathExtension(FileLayout.packageExtension)
                            value.applyFurnitureShapes(StudioFurnitureShape.read(package:package,house:false))
                            let scans = (try? RoomPackage.readScan(from: package)).map { [$0] } ?? []
                            colors.fillMissing(from: StudioScanPalette.fromPhotos(loadedPhotos, scans: scans))
                            value.recoverFloorRegions(scans:scans)
                            value.recoverObjectElevations(scans:scans)
                        }
                    }
                    if saved == nil { colors.apply(to: &value) }
                    return (value,colors)
                }.value
                try document.validate(); guard !Task.isCancelled else { return }; scanColors = colors; loaded = document; photos = loadedPhotos; notes = loadedNotes
            } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}

struct StudioEditorView: View {
    @State private var modelTransparency = 0.0
    @State private var showVisualStyle = false
    @State private var visualStyle = StudioVisualStyle.realistic
    var notes:[ARNote] = []
    var notesRoot:URL = ScanVoiceNoteLibrary.root
    @State private var selectedNote:ARNote?
    var photos: [SurveyPhotoImage] = []
    var scanColors = StudioScanPalette()
    @AppStorage("evidence.3d.photos") private var showPhotos = true
    @AppStorage("evidence.3d.audio") private var showNotes = true
    @AppStorage("evidence.3d.pins") private var showPins = true
    @State private var selectedPhoto: SurveyPhotoImage?
    @State private var multipleSelection = false
    let storageURL: URL
    @State private var session: SceneEditSession
    @State private var controller = StudioSceneController()
    @State private var moving = false
    @State private var rotating = false
    @State private var snapping = true
    @State private var allowOverlap = false
    @State private var cutaway = false
    @State private var showPlan = false
    @State private var showDimensions = false
    @State private var reset = 0
    @State private var story: Int
    @State private var showInspector = false
    @State private var showAppearance = false
    @State private var showEngineering = false
    @State private var showModelLibrary = false
    @State private var landscape = false
    @State private var canvasWidth: CGFloat = 393
    @State private var modelSearch = ""
    @State private var modelCategory = "All"
    @State private var error: String?
    @State private var status = ""
    @State private var busy = false
    @State private var hasSaved = false
    @State private var exportFile: StudioFile?
    @State private var exportType = UTType.data
    @State private var exportName = "Design"
    @State private var exporting = false
    @State private var exportTask: Task<Void,Never>?
    @State private var exportProgress = 0.0
    @State private var importing = false
    @State private var equipmentEditor: SceneEditObject?
    @State private var confirmRestore = false
    @FocusState private var viewportFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    init(document: SceneEditDocument,scanColors: StudioScanPalette = .init(),storageURL: URL,photos: [SurveyPhotoImage] = [],notes:[ARNote] = [],notesRoot:URL = ScanVoiceNoteLibrary.root) {
        self.notes = notes; self.notesRoot = notesRoot
        self.photos = photos
        self.scanColors = scanColors
        self.storageURL = storageURL
        _session = State(initialValue: SceneEditSession(document))
        _story = State(initialValue: document.shell.stories.first?.index ?? 0)
    }
    var body:some View {
        StudioViewSection { interactionEditor }
        .interactiveDismissDisabled(session.dirty || busy)
        .confirmationDialog("Restore design from scan?",isPresented:$confirmRestore,titleVisibility:.visible) {
            Button("Restore from scan",role:.destructive) { restoreFromScan() }
            Button("Cancel",role:.cancel) {}
        } message: { Text("Replace design edits with the original saved scan. You can undo this change. Save to update the existing design.") }
        .sheet(isPresented: $showAppearance) { StudioViewSection { appearance } }
        .sheet(isPresented: $showModelLibrary) { StudioViewSection { modelLibrary } }
        #if os(macOS)
        .sheet(item: $equipmentEditor) { item in StudioViewSection { equipmentSheet(item) } }
        #endif
        .alert("Studio",isPresented: Binding(get: { error != nil },set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
        .modifier(StudioExportPresentation(exporting:$exporting,document:exportFile,type:exportType,name:exportName,error:$error))
        .fileImporter(isPresented: $importing,allowedContentTypes: [.json]) { result in importProject(result) }
    }

    private var mediaEditor:some View {
        StudioViewSection { baseEditor }

        #if os(macOS)
        .toolbar { selectionToolbar }
        .sheet(item:$selectedPhoto) { photo in
            SurveyPhotoGallery(photos:photos,initial:photo.id) { controller.flyToPhoto($0.photo) }
        }
        #endif
        .sheet(item:$selectedNote) { note in VoiceNotePlayerSheet(note:note,root:notesRoot,displayTitle:VoiceNoteDisplayName.title(note,summary:ProjectScanSummary(house:session.document.shell),locale:locale),onSave:savedDisplayedNote) }
        .onChange(of:notes) { _,_ in refreshNoteVisibility() }
        .sheet(isPresented:$showVisualStyle) {
            NavigationStack {
                Form {
                    Picker("Visual style",selection:$visualStyle) {
                        ForEach(StudioVisualStyle.allCases,id:\.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    LabeledContent("Transparency",value:"\(Int(modelTransparency*100))%")
                    Slider(value:$modelTransparency,in:0...0.9,step:0.05) { Text("Transparency") }
                }.navigationTitle("Visual style")
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showVisualStyle = false } } }
            }
            #if os(iOS)
            .presentationDetents([.medium])
            #endif
        }
    }

    private var preferenceEditor:some View {
        StudioViewSection { mediaEditor }
        .onChange(of:colorScheme) { _,scheme in controller.darkAppearance = scheme == .dark }
        .onChange(of:modelTransparency) { _,value in controller.modelOpacity = 1-value }
        .onChange(of:visualStyle) { _,value in controller.visualStyle = value }
        .onChange(of:showPins) { _,_ in refreshNoteVisibility() }
        .onChange(of:showNotes) { _,_ in refreshNoteVisibility() }
        .onChange(of:showPhotos) { _,value in controller.setPhotos(value ? photos : []) }
        .onChange(of:photos) { _,value in controller.setPhotos(showPhotos ? value : []) }
        .onChange(of:selectedPhoto?.id) { _,id in controller.selectPhotoMarker(id) }
    }

    private var lifecycleEditor:some View {
        StudioViewSection { preferenceEditor }
        .onAppear { configureInteraction() }
        .onDisappear(perform:releaseInteraction)
        .task(id:session.document) { await autosaveAfterDelay() }
        .sheet(isPresented: engineeringPresented) { StudioEngineeringView(session: session) }
    }

    private var interactionEditor:some View {
        StudioViewSection { lifecycleEditor }
        .onChange(of: story) { _,_ in session.select(nil,multiple:false) }
        .onChange(of: session.selectedIDs) { _,ids in
            controller.selectedIDs = ids
        }
        .onChange(of:session.selectedID) { _,id in
            if !multipleSelection { session.selectedIDs = Set(id.map { [$0] } ?? []) }
        }
        .onChange(of: multipleSelection) { _,enabled in
            moving = false; rotating = false
            controller.onSelect = { session.select($0,multiple:enabled) }
            if !enabled { session.select(session.selectedID,multiple:false) }
        }
        .onChange(of: session.document.objects.map(\.id)) { _,ids in
            session.selectedIDs.formIntersection(Set(ids))
            if let selected = session.selectedID,!ids.contains(selected) { session.selectedID = nil }
        }
    }

    private func autosaveAfterDelay() async {
        do {
            try await Task.sleep(for:.milliseconds(900))
            guard !Task.isCancelled,!busy,session.dirty else { return }
            try await persistDesign()
        } catch is CancellationError {} catch { self.error = error.localizedDescription }
    }
    private var engineeringPresented:Binding<Bool> {
        Binding(get:{ showEngineering && !inspectorPresentedModally },set:{ showEngineering = $0 })
    }
    private func refreshNoteVisibility() { controller.setNotes(notes.filter { $0.audioFileName == nil ? showPins : showNotes }) }

    private var baseEditor:some View {
        StudioViewSection { editorLayout }
        .disabled(busy).allowsHitTesting(!busy)
        .overlay {
            if busy && exportTask == nil { DWalkLoadingView() }
            if exportTask != nil {
                VStack(spacing:12) {
                    ProgressView("export.generating",value:exportProgress,total:1)
                    Button("Cancel") { exportTask?.cancel() }
                }.padding(24).frame(width:280).dsMaterial(in:RoundedRectangle(cornerRadius:DS.Radius.floating))
            }
        }
        .navigationTitle(session.document.title)
        #if os(macOS)
        .background(StudioWindowGuard(dirty:{ session.dirty },save:{ try await persistDesign() }))
        #endif
        .focusedSceneValue(\.studioSession, session)
        #if os(iOS)
        .toolbar(.hidden,for:.navigationBar)
        .scanWorkspaceFocus()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in landscape = size.width > size.height; canvasWidth = size.width }
        .sheet(isPresented: Binding(get: { showInspector && !landscape },set: { if !landscape { showInspector = $0 } })) {
            NavigationStack {
                inspector.navigationTitle("Object properties")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showInspector = false } } }
            }
            .sheet(item: $equipmentEditor) { item in equipmentSheet(item) }
            .sheet(isPresented: $showEngineering) { StudioEngineeringView(session: session) }
            .presentationDetents([.medium,.large])
            .presentationDragIndicator(.visible)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        #else
        .frame(minWidth: 760,minHeight: 650)
        .toolbar { desktopToolbar }
        .inspector(isPresented: $showInspector) {
            inspector
                .frame(minWidth: 280, idealWidth: 320)
        }
        #endif
    }
    private func releaseInteraction() {
        exportTask?.cancel()
        session.onSave = nil; session.selectAllOnFloor = nil
        controller.onSelect = nil; controller.onMove = nil; controller.onRotate = nil
        controller.onPhoto = nil; controller.onNote = nil
    }
    private func savedDisplayedNote(_ saved:ARNote) {
        var updated = notes
        if let i = updated.firstIndex(where:{ $0.id == saved.id }) {
            updated[i] = saved.applyingPresentation(from: updated[i])
        }
        controller.setNotes(updated.filter { $0.audioFileName == nil ? showPins : showNotes })
    }
    @ToolbarContentBuilder private var selectionToolbar: some ToolbarContent {
        ToolbarItem {
            Menu {
                Toggle("Select multiple",isOn: $multipleSelection)
                Button("Select all objects on this floor") { selectAllObjects() }
                Button("Delete selected",role: .destructive) { perform { try session.deleteSelection() } }
                    .disabled(session.selectedIDs.isEmpty)
                Button("Clear selection") { session.select(nil,multiple: false) }
            } label: { Label("Selection",systemImage: "checkmark.circle") }
        }
        ToolbarItem {
            if !photos.isEmpty { Toggle("Photos",isOn: $showPhotos).toggleStyle(.button) }
        }
    }
    private func selectAllObjects() {
        multipleSelection = true; session.selectedID = nil
        session.selectedIDs = Set(session.document.presentationObjects.filter { $0.story == story }.map(\.id))
    }
    private func configureInteraction() {
            controller.darkAppearance = colorScheme == .dark
            hasSaved = FileManager.default.fileExists(atPath: storageURL.path)
            session.onSave = { save() }
            session.selectAllOnFloor = {
                multipleSelection = true
                session.selectedIDs = Set(session.document.presentationObjects.filter { $0.story == story }.map(\.id))
                session.selectedID = nil
            }
            controller.setNotes(notes.filter { $0.audioFileName == nil ? showPins : showNotes })
            controller.onNote = { id in selectedNote = notes.first { $0.id == id } }
            controller.setPhotos(showPhotos ? photos : [])
            controller.onPhoto = { id in showInspector = false; selectedPhoto = photos.first { $0.id == id } }
            controller.onSelect = { session.select($0,multiple:multipleSelection) }
            controller.onRotate = { id,angle in
                guard var item = session.document.objects.first(where: { $0.id == id }) else { return false }
                item.yaw += angle
                if snapping { item.yaw = (item.yaw/(Double.pi/12)).rounded()*(Double.pi/12) }
                do { try update(item); return true } catch { self.error = error.localizedDescription; return false }
            }
            controller.onMove = { id,position in
                guard var item = session.document.objects.first(where: { $0.id == id }) else { return false }
                item.position = position
                if snapping { item = StudioPlacement.snapped(item,in: session.document,axis: controller.movementAxis) }
                do { try update(item); return true } catch { self.error = error.localizedDescription; return false }
            }
    }

    private var engineeringViewBinding:Binding<StudioEngineering.ViewMode> {
        Binding(get:{ session.document.engineering?.view ?? .all },set:{ mode in
            try? session.change { value in
                var engineering = value.engineering ?? StudioEngineering()
                engineering.view = mode; value.engineering = engineering
            }
        })
    }
    #if os(macOS)
    @ToolbarContentBuilder private var desktopToolbar:some ToolbarContent {
            ToolbarItem(placement: .navigation) {
                if session.document.shell.stories.count > 1 {
                    Picker("house.story", selection: $story) {
                        ForEach(session.document.shell.stories, id: \.index) { story in
                            Text(StoryNaming.localizedName(for: story.index)).tag(story.index)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
            ToolbarItem(placement: .principal) {
                Picker("View mode", selection: engineeringViewBinding) {
                    Text("All").tag(StudioEngineering.ViewMode.all)
                    Text("Existing").tag(StudioEngineering.ViewMode.existing)
                    Text("Demolition").tag(StudioEngineering.ViewMode.demolition)
                    Text("Proposed").tag(StudioEngineering.ViewMode.proposed)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 300)
            }
            ToolbarItemGroup(placement: .automatic) {
                Toggle(isOn: $showPhotos) { Label("Photos", systemImage: "camera") }
                Toggle(isOn: $showDimensions) { Label("Dimensions", systemImage: "ruler") }
                Button { showAppearance = true } label: { Label("Appearance", systemImage: "paintpalette") }
                Button { showEngineering = true } label: { Label("Engineering", systemImage: "hammer") }
                Button { export3D(.usdz) } label: { Label("Export", systemImage: "square.and.arrow.up") }
                Button { showInspector.toggle() } label: { Label("Inspector", systemImage: "sidebar.trailing") }
                Button { confirmRestore = true } label: { Label("Restore from scan",systemImage:DS.Symbol.restoreScan) }
                saveButton
            }
        }
    #endif
    @ViewBuilder private var editorLayout: some View {
        #if os(iOS)
        ZStack {
            viewport.ignoresSafeArea()
            if session.document.source == .technical && session.document.objects.isEmpty { technikEmptyState }
            VStack(spacing:10) {
                phoneHeader
                if session.document.shell.stories.count > 1 {
                    Picker("Level",selection:$story) { ForEach(session.document.shell.stories,id: \.index) { Text(StoryNaming.localizedName(for:$0.index)).tag($0.index) } }
                        .padding(8).dsMaterial(in:Capsule())
                }
                Spacer(minLength:0)
                if session.selected != nil || multipleSelection { selectionHUD }
                if !status.isEmpty { Text(status).font(.caption).padding(8).dsMaterial(in:Capsule()) }
                phoneDock
            }.padding(.horizontal,12).padding(.top,8).padding(.bottom,4)
            if let photo = selectedPhoto {
                VStack {
                    if !landscape { Spacer() }
                    HStack {
                        if landscape { Spacer() }
                        VStack(spacing:8) {
                            HStack {
                                Text(photo.title).font(.headline).lineLimit(1)
                                Spacer()
                                Button { controller.flyToPhoto(photo.photo) } label: { Image(systemName:"viewfinder") }.accessibilityLabel("Go to photo camera position")
                                Button { selectedPhoto = nil } label: { Image(systemName:"xmark.circle.fill") }.accessibilityLabel("Close photo")
                            }.buttonStyle(.bordered)
                            SurveyPhotoCanvas(data:photo.jpegData,cameraPose:photo.photo.pose)
                        }.padding(12)
                            .frame(width:landscape ? min(380,canvasWidth*0.42) : nil,height:landscape ? 220 : 310)
                            .dsMaterial(in:RoundedRectangle(cornerRadius:DS.Radius.toolbar))
                    }
                    if landscape { Spacer() }
                }.padding(.horizontal,12).padding(.top,70).padding(.bottom,70)
            }
            if showInspector && landscape {
                HStack { Spacer(); inspector.frame(width:min(340,canvasWidth*0.4)).dsMaterial() }.padding(.top,70).padding(.bottom,70)
            }
        }
        #else
        VStack(spacing: 0) {
            HStack {
                Picker("Interaction",selection: interaction) { Text("Orbit").tag("orbit"); Text("Move").tag("move"); Text("Rotate").tag("rotate") }.pickerStyle(.segmented).labelsHidden().frame(maxWidth: 260)
                Spacer()
                Button { showPlan.toggle() } label: { Label(showPlan ? "3D" : "2D",systemImage:showPlan ? DS.Symbol.studio : DS.Symbol.floorPlan) }
                Button { reset += 1 } label: { Label("Reset camera",systemImage: "scope") }.labelStyle(.iconOnly)
                Button { showInspector.toggle() } label: { Label("Objects",systemImage: "slider.horizontal.3") }.labelStyle(.iconOnly)
            }.padding(10)
            if session.document.shell.stories.count > 1 {
                Picker("Floor",selection: $story) {
                    ForEach(session.document.shell.stories,id: \.index) { Text(StoryNaming.localizedName(for: $0.index)).tag($0.index) }
                }.padding(.horizontal)
            }
            ZStack {
                viewport
                if session.document.source == .technical && session.document.objects.isEmpty {
                    technikEmptyState
                }
            }
            HStack {
                Text(AppLanguage.text(busy ? "Working…" : status.isEmpty ? rotating ? "Drag the rotation ring. Changes are design edits." : moving ? "Drag an object to move it. Changes are design edits." : "Tap furniture to select · drag to orbit · pinch to zoom" : status))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                Text(AppLanguage.text(session.dirty || !hasSaved ? "Unsaved design" : "Design saved")).font(.caption).foregroundStyle(.secondary)
            }.padding(10)
        }
        #endif
    }
    private var technikEmptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "wrench.and.screwdriver.fill")
                .dsIcon(.capture)
                .foregroundStyle(Color.accentColor)
            Text("Technik Studio · No Equipment Placed")
                .font(.headline)
            Text("Generate a complete standard technical room layout with boiler, buffer tank, pump, manifold, expansion vessel, electrical panel, and pipes.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 300)
            HStack(spacing: 12) {
                Button {
                    perform { try session.change { $0.generateModularTechnikLayout() } }
                } label: {
                    Label("Generate equipment", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                }
                .dsProminentControl()
                .buttonBorderShape(.capsule)
                Button {
                    showModelLibrary = true
                } label: {
                    Label("Browse MEP", systemImage: "plus")
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }
        }
        .padding(20)
        .dsMaterial(in:RoundedRectangle(cornerRadius: DS.Radius.project))
        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
        .padding(.horizontal, 24)
    }
    private var phoneHeader: some View {
        VStack(alignment: .leading,spacing:DS.Spacing.s) {
            if textSize.isAccessibilitySize || canvasWidth < 350 { phoneDocumentLabel }
            HStack(spacing:DS.Spacing.s) {
                Button { requestClose() } label: { Image(systemName:"chevron.left").frame(width:DS.Size.minimumTouchTarget,height:DS.Size.minimumTouchTarget) }
                    .accessibilityLabel("Back").dsMaterial(in:Circle())
                if !textSize.isAccessibilitySize && canvasWidth >= 350 { phoneDocumentLabel }
                Spacer(minLength:0)
                HStack(spacing:0) {
                    undoButton.labelStyle(.iconOnly).frame(minWidth:DS.Size.minimumTouchTarget,minHeight:DS.Size.minimumTouchTarget)
                    Button { session.redo() } label: { Image(systemName:"arrow.uturn.forward").frame(width:DS.Size.minimumTouchTarget,height:DS.Size.minimumTouchTarget) }
                        .accessibilityLabel("Redo").disabled(session.redoStack.isEmpty || busy)
                }
                .dsMaterial(in:Capsule())
                saveButton.dsProminentControl().buttonBorderShape(.capsule)
                Button { confirmRestore = true } label: { Label("Restore from scan",systemImage:DS.Symbol.restoreScan).labelStyle(.iconOnly) }
                    .buttonStyle(DSCanvasToolStyle()).disabled(busy)
            }
        }
    }
    private var phoneDocumentLabel:some View {
        VStack(alignment:.leading,spacing:DS.Spacing.xs) {
            Text(session.document.title).font(.headline)
            Text(AppLanguage.text(session.dirty || !hasSaved ? "Unsaved design" : "Design saved")).font(.caption).foregroundStyle(.secondary)
        }.lineLimit(1).padding(.horizontal,DS.Spacing.m).padding(.vertical,DS.Spacing.s).dsMaterial(in:Capsule())
    }
    private var phoneDock:some View { StudioViewSection { phoneDockContent } }
    @ViewBuilder private var phoneDockContent: some View {
        if textSize.isAccessibilitySize {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { phoneDockActions }.frame(minWidth: 660).padding(.horizontal,8).padding(.vertical,6)
            }.scrollIndicators(.hidden).fixedSize(horizontal: false,vertical: true)
                .dsMaterial(in:RoundedRectangle(cornerRadius: DS.Radius.project))
        } else {
            HStack(spacing: 0) { phoneDockActions }.padding(.horizontal,4).padding(.vertical,3).dsMaterial(in:Capsule())
        }
    }
    @ViewBuilder private var selectionHUD: some View {
        ScrollView(.horizontal) {
        HStack {
            Toggle("Select multiple",isOn:$multipleSelection).toggleStyle(.button)
            if multipleSelection {
                Text(AppLanguage.text("Selected")+": "+String(session.selectedIDs.count))
                Button("Delete selected",role:.destructive) { perform { try session.deleteSelection() } }
                    .disabled(session.selectedIDs.isEmpty)
                Button("Clear") { session.selectedIDs = []; session.selectedID = nil }
            }
        }.padding(8)
        }.scrollIndicators(.hidden).fixedSize(horizontal:false,vertical:true)
            .dsMaterial(in:RoundedRectangle(cornerRadius:DS.Radius.panel))
        if let item = session.selected {
            HStack {
                VStack(alignment: .leading,spacing: 3) {
                    Text(item.name).font(.subheadline.bold())
                    if rotating { Text(AppLanguage.text(snapping ? "Drag the ring to rotate · snapping uses 15° steps" : "Drag the ring to rotate")).font(.caption).foregroundStyle(.secondary) }
                    else if moving { Text("Drag X / Y / Z arrows or drag the object across the floor").font(.caption).foregroundStyle(.secondary) }
                    Text("\(item.size.x,specifier: "%.2f") × \(item.size.y,specifier: "%.2f") × \(item.size.z,specifier: "%.2f") m").font(.caption).monospacedDigit()
                }
                Spacer()
                Button("Edit") { showInspector = true }.buttonStyle(.bordered)
            }.padding(.horizontal,12).padding(.vertical,6).dsMaterial(in:RoundedRectangle(cornerRadius: DS.Radius.card))
        }
    }
    @ViewBuilder private var phoneDockActions: some View {
        Menu {
            Button("Select") { moving = false; rotating = false }
            Toggle("Select multiple",isOn:$multipleSelection)
            Button("Select all on this floor") { selectAllObjects() }
            Button("Clear selection") { session.select(nil,multiple:false) }
        } label: { dockLabel("Select",icon:"cursorarrow",active:!moving && !rotating) }
        Button { showModelLibrary = true } label: { dockLabel("Add",icon:"plus",active:showModelLibrary) }
        Button { moving.toggle(); rotating = false } label: { dockLabel("Move",icon:"arrow.up.and.down.and.arrow.left.and.right",active:moving) }
            .disabled(showPlan || multipleSelection)
        Button { rotating.toggle(); moving = false } label: { dockLabel("Rotate",icon:"arrow.triangle.2.circlepath",active:rotating) }
            .disabled(showPlan || multipleSelection)
        Button { selectedPhoto = nil; showInspector.toggle() } label: { dockLabel("Edit",icon: "slider.horizontal.3",active: showInspector) }
        Button { showVisualStyle = true } label: { dockLabel("Visual style",icon:"paintpalette",active:visualStyle != .realistic) }
        Menu { designActions } label: { dockLabel("More",icon: "ellipsis",active: showPlan || showEngineering) }
    }
    private var interaction: Binding<String> {
        Binding(get: { rotating ? "rotate" : moving ? "move" : "orbit" },set: { value in moving = value == "move"; rotating = value == "rotate" })
    }
    @ViewBuilder private var viewport: some View {
        if showPlan { Plan2DView(house: House(id: session.document.shell.id,name: session.document.title,stories: session.document.plan.stories.filter { $0.index == story })) }
        else {
            StudioViewport(controller: controller,document: session.document,story: story,cutaway: cutaway,selected: session.selectedID,moving: moving && (session.document.engineering?.view == nil || session.document.engineering?.view == .all || session.document.engineering?.view == .proposed),reset: reset,showDimensions: showDimensions,rotating: rotating && (session.document.engineering?.view == nil || session.document.engineering?.view == .all || session.document.engineering?.view == .proposed))
                #if os(macOS)
                .focusable().focused($viewportFocused)
                .focusedValue(\.studioViewportSession,viewportFocused ? session : nil)
                .simultaneousGesture(TapGesture().onEnded { viewportFocused = true })
                .onKeyPress(keys:[.leftArrow,.rightArrow,.upArrow,.downArrow],phases:[.down,.repeat]) { press in
                    guard viewportFocused,press.modifiers.subtracting(.shift).isEmpty else { return .ignored }
                    let step = press.modifiers.contains(.shift) ? 0.10 : 0.01
                    nudgeSelected(dx:press.key == .leftArrow ? -step : press.key == .rightArrow ? step : 0,
                                  dz:press.key == .upArrow ? -step : press.key == .downArrow ? step : 0)
                    return .handled
                }
                .onDeleteCommand { if viewportFocused { perform { try session.deleteSelection() } } }
                #endif
                .frame(maxWidth: .infinity,minHeight: 200,maxHeight: .infinity)
        }
    }
    private var closeButton: some View { Button("Close") { requestClose() }.disabled(busy) }
    private func equipmentSheet(_ item: SceneEditObject) -> some View {
        StudioTechnicalDataView(data: item.technicalData ?? .init()) { data in
            var updated = item; updated.technicalData = data; try session.update(updated)
        }
    }
    private func requestClose() {
        guard !busy else { return }
        if session.dirty || !hasSaved { save(close:true) } else { dismiss() }
    }
    private var saveButton: some View { Button("Save") { save() }.disabled(busy || (!session.dirty && hasSaved)) }
    private var undoButton: some View { Button { session.undo() } label: { Label("Undo",systemImage: "arrow.uturn.backward") }.disabled(session.undoStack.isEmpty || busy) }
    private var catalogue: [SceneFurniture] {
        if session.document.source == .technical { return [.pipe,.roundDuct,.rectangularDuct,.boiler,.tank,.radiator,.pump,.manifold,.electricalPanel,.box,.cylinder] }
        return [.sofa,.bed,.chair,.table,.television,.cabinet,.refrigerator,.stove,.sink,.toilet,.bathtub,.shower,.washer,.desk,.officeChair,.conferenceTable,.computer,.monitor,.bookshelf,.whiteboard,.radiator,.box,.cylinder,.car,.plant,.stairs]
    }
    private var filteredCatalogue: [SceneFurniture] {
        catalogue.filter { family in
            let matchesSearch = modelSearch.isEmpty || family.title.localizedCaseInsensitiveContains(modelSearch)
            guard matchesSearch else { return false }
            if session.document.source == .technical || modelCategory == "All" { return true }
            switch modelCategory {
            case "Office":
                return [.desk, .officeChair, .conferenceTable, .computer, .monitor, .bookshelf, .whiteboard].contains(family)
            case "Living":
                return [.sofa, .bed, .chair, .table, .television, .cabinet, .bookshelf, .box, .cylinder].contains(family)
            case "Kitchen & Bath":
                return [.refrigerator, .stove, .sink, .toilet, .bathtub, .shower, .washer].contains(family)
            default:
                return true
            }
        }
    }
    private var modelMenu:some View { StudioModelMenu(catalogue:catalogue,disabled:session.document.objects.count >= 500,onAdd:add) }
    private var designOptions: some View {
        Menu { designActions } label: { Label("Design options",systemImage:DS.Symbol.options) }.disabled(busy)
    }
    private var designActions:some View { StudioViewSection { designActionContent } }
    @ViewBuilder private var designActionContent: some View {
                    Button { confirmRestore = true } label: { Label("Restore from scan",systemImage:DS.Symbol.restoreScan) }
                    undoButton
                    Button("Redo") { session.redo() }.disabled(session.redoStack.isEmpty)
                    Toggle("Multiple selection",isOn:$multipleSelection)
                    Button("Select all on this floor") {
                        multipleSelection = true; session.selectedID = nil
                        session.selectedIDs = Set(session.document.presentationObjects.filter { $0.story == story }.map(\.id))
                    }
                    Button("Delete selected",role:.destructive) { perform { try session.deleteSelection() } }
                        .disabled(session.selectedIDs.isEmpty)
                    Button("Clear selection") { session.select(nil,multiple:false) }
                    Toggle("Photos",isOn:$showPhotos)
                    Toggle("Voice notes",isOn:$showNotes)
                    Toggle("Pins",isOn:$showPins)
                    Button(AppLanguage.text(showPlan ? "Show 3D" : "Show 2D plan")) { showPlan.toggle() }
                    Button("Reset camera") { reset += 1 }
                    Toggle("3D dimensions",isOn: $showDimensions)
                    if session.document.shell.stories.count > 1 {
                        Picker("Floor",selection: $story) { ForEach(session.document.shell.stories,id: \.index) { Text(StoryNaming.localizedName(for: $0.index)).tag($0.index) } }
                    }
                    Button("Engineering · renovation & issues") { showEngineering = true }
                    Button("Appearance") { showAppearance = true }
                    Toggle("Cutaway view · hide front walls",isOn: $cutaway)
                    Toggle("Snap · 5 cm grid and walls",isOn: $snapping)
                    Toggle("Allow overlaps · intentional connections",isOn: $allowOverlap)
                    Button("Check current floor overlaps") { checkOverlaps() }
                    if session.document.source == .technical {
                        Divider()
                        Button("Generate Technik equipment layout") {
                            perform { try session.change { $0.generateModularTechnikLayout() } }
                        }
                    }
                    Divider()
                    Menu(session.document.source == .technical ? "Add equipment" : "Add model") { modelMenu }
                    Button("Import design project…") { importing = true }
                    Menu("Export edited design") {
                        Button("PNG image · current view") { image() }.disabled(showPlan)
                        ForEach(StudioExporter.Format.allCases,id: \.self) { format in Button(AppLanguage.text(format == .csv ? "Engineering register · CSV" : format == .project ? "Editable project · JSON" : format == .obj ? "OBJ + materials · current floor · ZIP" : format == .usdz ? "USDZ · current floor" : format.rawValue.uppercased())) { export(format) } }
                    }
    }
    private func dockLabel(_ title: String,icon: String,active: Bool = false) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).dsIcon(.small,weight:.medium).frame(height: 20)
            Text(AppLanguage.text(title)).font(.caption2.weight(.medium)).lineLimit(1)
        }.frame(maxWidth: .infinity,minHeight: 44)
            .foregroundStyle(active ? Color.accentColor : Color.primary)
            .background(active ? Color.accentColor.opacity(0.16) : Color.clear,in: RoundedRectangle(cornerRadius: DS.Radius.card))
            .accessibilityAddTraits(active ? .isSelected : [])
            .contentShape(Rectangle())
    }
    private var modelLibrary: some View {
        NavigationStack {
            ScrollView {
                if session.document.source == .technical {
                    Button {
                        perform {
                            try session.change { $0.generateModularTechnikLayout() }
                            showModelLibrary = false
                        }
                    } label: {
                        HStack {
                            Image(systemName: "sparkles")
                                .font(.title3)
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Generate standard equipment layout")
                                    .font(.subheadline.bold())
                                Text("Populate boiler, buffer tank, pump, manifold, panel, and pipes")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.card))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.top, 8)
                }
                if session.document.source != .technical {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(["All", "Office", "Living", "Kitchen & Bath"], id: \.self) { category in
                                Button {
                                    modelCategory = category
                                } label: {
                                    Text(category)
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(modelCategory == category ? Color.accentColor : Color.secondary.opacity(0.15), in: Capsule())
                                        .foregroundStyle(modelCategory == category ? .black : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 4)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130),spacing: 12)],spacing: 12) {
                    ForEach(filteredCatalogue) { family in
                        Button { add(family) } label: {
                            VStack(spacing: 10) {
                                Image(systemName: family.symbol).font(.title2)
                                Text(family.title).font(.subheadline.weight(.semibold))
                                Text("\(family.defaultSize.x,specifier: "%.2f") × \(family.defaultSize.y,specifier: "%.2f") × \(family.defaultSize.z,specifier: "%.2f") m").font(.caption2).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity,minHeight: 100).padding(8)
                                .background(.quaternary,in: RoundedRectangle(cornerRadius: DS.Radius.inspector))
                        }.buttonStyle(.plain).disabled(session.document.objects.count >= 500)
                    }
                }.padding()
            }
            .searchable(text: $modelSearch,prompt: "Find a model")
            .navigationTitle(session.document.source == .technical ? "MEP models" : "Furniture")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showModelLibrary = false } } }
        }
        #if os(iOS)
        .presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
        #else
        .frame(minWidth: 500,minHeight: 500)
        #endif
    }
    private var inspectorPresentedModally: Bool {
        #if os(iOS)
        showInspector && !landscape
        #else
        false
        #endif
    }
    private var inspector: some View {
        Form {
            Section {
                Picker("Selected object",selection: $session.selectedID) {
                    Text("Choose an object").tag(UUID?.none)
                    ForEach(session.document.objects.filter { $0.story == story }) { Text($0.name).tag(Optional($0.id)) }
                }
                if let item = session.selected {
                    StudioObjectFields(item: item,catalogue: catalogue,replace: { family in replace(item,with: family) }) { updated in perform { try update(updated) } }
                        .id(item.id)
                    Button("Engineering · phase, verification & issue") { showEngineering = true }
                    if session.document.engineering?.view == .existing || session.document.engineering?.view == .demolition {
                        Text("This view uses the saved scan envelope where available. Choose All or Proposed in Engineering to inspect design edits.").font(.caption).foregroundStyle(.secondary)
                    }
                    if session.document.source != .technical {
                        Button("Use furniture default size") { replace(item,with: item.family) }
                        if item.axis == nil {
                            Button("Face into room",systemImage:"arrow.up.forward") {
                                perform { try update(StudioPlacement.facingRoom(item,in:session.document)) }
                            }
                            Button("Turn furniture around",systemImage:"arrow.uturn.backward") {
                                var updated = item; updated.yaw += .pi
                                perform { try update(updated) }
                            }
                            Text("Furniture fronts face local +Z. These are design adjustments; captured orientation stays available in Restore scan position.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if session.document.source == .technical {
                        Button("Equipment data · German references") { equipmentEditor = item }
                    }
                    if let reference = item.scanReference {
                        HStack {
                            Button("Fit scanned size") { var updated = item; updated.size = reference.size; perform { try update(updated) } }
                            Spacer()
                            Button("Restore scan position") {
                                var updated = item; updated.position = reference.position; updated.yaw = reference.yaw; updated.axis = reference.axis; updated.crossAxis = reference.crossAxis
                                perform { try update(updated) }
                            }
                        }
                    }
                    HStack {
                        Button("Duplicate") { duplicate(item) }.disabled(session.document.objects.count >= 500)
                        Spacer()
                        Button("Delete",role: .destructive) { perform { try session.change { $0.objects.removeAll { $0.id == item.id } }; session.selectedID = nil } }
                    }
                } else {
                    Text("The original scan is preserved. Add models from Design options, or select a recognised object. Unknown elements are not automatically invented.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }.formStyle(.grouped)
    }
    private var appearance: some View {
        NavigationStack {
            Form {
                if session.document.source != .technical {
                    Section("Doors & windows · SmartBau style") {
                        Picker("Door template",selection: Binding(get: { session.document.doorTemplate ?? .single },set: { value in perform { try session.change { $0.doorTemplate = value } } })) {
                            ForEach(SceneEditDocument.DoorTemplate.allCases,id: \.self) { Text(AppLanguage.text($0.rawValue)).tag($0) }
                        }
                        Stepper("Door opening: \(Int(session.document.doorOpeningDegrees ?? 0))°",value: Binding(get: { session.document.doorOpeningDegrees ?? 0 },set: { value in perform { try session.change { $0.doorOpeningDegrees = value } } }),in: 0...120,step: 5)
                        Picker("Window template",selection: Binding(get: { session.document.windowTemplate ?? .casement },set: { value in perform { try session.change { $0.windowTemplate = value } } })) {
                            ForEach(SceneEditDocument.WindowTemplate.allCases,id: \.self) { Text($0 == .doubleHung ? "Double hung" : $0.rawValue.capitalized).tag($0) }
                        }
                        if session.document.windowTemplate == nil || session.document.windowTemplate == .casement {
                            Stepper("Window opening: \(Int(session.document.windowOpeningDegrees ?? 0))°",value: Binding(get: { session.document.windowOpeningDegrees ?? 0 },set: { value in perform { try session.change { $0.windowOpeningDegrees = value } } }),in: 0...90,step: 5)
                        }
                        Text("Templates fit the scanned opening. Leaf, frame, hardware and operation are design choices, not detected construction details. Opening poses do not verify clearances.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if session.document.source == .technical {
                    Section("Technik templates") {
                        Picker("Template",selection: Binding(get: { session.document.technicalTemplate ?? .captured },set: { value in
                            perform { try session.change { $0.applyTechnicalTemplate(value) } }
                        })) {
                            ForEach(SceneEditDocument.TechnicalTemplate.allCases,id: \.self) { Text($0.title).tag($0) }
                        }
                        Text("Generic equipment shapes stay within the measured envelope. Category colours are a display palette, not system identification. Captured colours restores retained camera samples. Templates never alter dimensions, routes or source evidence.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("Visual style") {
                    Picker("Visual style",selection:$visualStyle) {
                        ForEach(StudioVisualStyle.allCases,id:\.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                }
                Section("Interior") {
                  if session.document.source != .technical {
                    if !scanColors.isEmpty {
                        Button("Use scan colours") {
                            perform { try session.change { scanColors.apply(to: &$0) } }
                        }
                        Text("Approximate colours from the camera. Lighting and shadows affect the match.").font(.caption).foregroundStyle(.secondary)
                    }
                    Picker("Style",selection: Binding(get: { session.document.interior },set: { value in perform { try session.change { $0.apply(value) } } })) {
                        ForEach(SceneEditDocument.Interior.allCases,id: \.self) { Text(AppLanguage.text($0.rawValue)).tag($0) }
                    }
                  }
                    ColorPicker("Walls",selection: colorBinding(wall: true),supportsOpacity: false)
                    ColorPicker("Floor",selection: colorBinding(wall: false),supportsOpacity: false)
                    if session.document.source != .technical {
                        Picker("Floor finish",selection: Binding(get: { session.document.floorFinish ?? .wood },set: { value in perform { try session.change { $0.floorFinish = value; $0.floorPatternSize = nil } } })) {
                            ForEach(SceneEditDocument.FloorFinish.allCases,id: \.self) { Text(AppLanguage.text($0.rawValue)).tag($0) }
                        }
                        Menu("Tile presets") {
                            ForEach(StudioFloorPresets.tiles) { tile in
                                Button(AppLanguage.text(tile.name)) {
                                    perform { try session.change {
                                        $0.floorFinish = .tile; $0.floorColor = tile.color; $0.floorPatternSize = tile.repeatMetres
                                    } }
                                }
                            }
                        }
                        if (session.document.floorFinish ?? .wood) == .wood {
                            Text("Wood follows the longest wall on each floor.").font(.caption).foregroundStyle(.secondary)
                        }
                        if session.document.floorFinish != .plain {
                            Stepper("Pattern repeat: \((session.document.floorPatternSize ?? (session.document.floorFinish == .tile ? 0.3 : 0.72)).formatted()) m",value: Binding(get: { session.document.floorPatternSize ?? (session.document.floorFinish == .tile ? 0.3 : 0.72) },set: { value in perform { try session.change { $0.floorPatternSize = value } } }),in: 0.1...2,step: 0.05)
                            Text("Presentation pattern only; not a measured tile or board size.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if session.document.source != .technical { Section("Lighting and mood") {
                    Picker("Lighting",selection: Binding(get: { session.document.lighting },set: { value in perform { try session.change { $0.lighting = value } } })) {
                        ForEach(SceneEditDocument.Lighting.allCases,id: \.self) { Text(AppLanguage.text($0.rawValue)).tag($0) }
                    }
                    Picker("Season",selection: Binding(get: { session.document.season },set: { value in perform { try session.change { $0.season = value } } })) {
                        ForEach(SceneEditDocument.Season.allCases,id: \.self) { Text(AppLanguage.text($0.rawValue)).tag($0) }
                    }
                    Text("Season changes the lighting mood. Styles recolour design furniture; scan evidence and measured geometry stay intact. Exports preserve model materials; PNG captures this lighting and camera view.").font(.caption)
                } }
            }.formStyle(.grouped).navigationTitle("Appearance")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showAppearance = false } } }
        }
        #if os(macOS)
        .frame(minWidth: 450,minHeight: 400)
        #else
        .presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
        #endif
    }
    private func colorBinding(wall: Bool) -> Binding<Color> {
        Binding(get: { StudioObjectFields.color(wall ? session.document.wallColor : session.document.floorColor) },set: { color in
            guard let rgb = StudioObjectFields.rgb(color) else { return }
            perform { try session.change { if wall { $0.wallColor = rgb } else { $0.floorColor = rgb } } }
        })
    }
    private func perform(_ action: () throws -> Void) { do { try action(); status = "" } catch { self.error = error.localizedDescription } }
    private func update(_ item: SceneEditObject) throws {
        if !allowOverlap,let old = session.document.objects.first(where: { $0.id == item.id }),
           old.position != item.position || old.size != item.size || old.yaw != item.yaw || old.axis != item.axis || old.crossAxis != item.crossAxis {
            try StudioPlacement.check(item,in: session.document)
        }
        try session.update(item)
    }
    private func replace(_ item: SceneEditObject,with family: SceneFurniture) {
        perform {
            var next = item; next.replaceFamily(family,preserveMeasurements: session.document.source == .technical)
            next = try StudioPlacement.available(next,in: session.document,allowOverlap: allowOverlap)
            try session.update(next)
            status = session.document.source == .technical ? "Element type changed. Survey dimensions and orientation are preserved." : "Using default \(family.title.lowercased()) dimensions. Fit scanned size restores the scan envelope."
        }
    }
    private func add(_ family: SceneFurniture) {
        let bounds = session.document.shell.bounds,size = family.defaultSize
        let item = SceneEditObject(origin: "User-added design model; not scan evidence",name: family.title,family: family,position: .init(x: bounds.isEmpty ? 0 : bounds.center.x,y: size.y/2,z: bounds.isEmpty ? 0 : -bounds.center.y),size: size,story: story)
        perform {
            try session.addDesignObject(item,allowOverlap: allowOverlap)
            showModelLibrary = false
        }
    }
    private func duplicate(_ item: SceneEditObject) {
        var copy = item; copy.id = UUID(); copy.sourceID = nil; copy.scanReference = nil; copy.origin = "User-created duplicate"; copy.name = String((item.name+" copy").prefix(120)); copy.position.x += 0.25
        perform {
            try session.addDesignObject(copy,allowOverlap: allowOverlap)
        }
    }
    private func nudgeSelected(dx: Double, dz: Double) {
        perform { try session.nudgeSelection(dx:dx,dz:dz,allowOverlap:allowOverlap) }
    }

    private func export3D(_ format: StudioExporter.Format) {
        export(format)
    }

    private func save(close: Bool = false) {
        Task { @MainActor in
            do {
                try await persistDesign()
                if close { dismiss() }
            } catch { self.error = error.localizedDescription }
        }
    }
    private func restoreFromScan() {
        guard !busy else { return }; busy = true
        let source = session.document.source,id = session.document.originalScanID ?? session.document.sourceID
        let root = storageURL.deletingLastPathComponent().deletingLastPathComponent()
        Task { @MainActor in
            defer { busy = false }
            do {
                let seed = try await BackgroundWork.run { try StudioScanSeed.load(source:source,id:id,root:root) }
                try session.restoreFromScan(seed)
                story = session.document.shell.stories.first?.index ?? 0
                moving = false; rotating = false; reset += 1
            } catch { self.error = error.localizedDescription }
        }
    }
    private func persistDesign() async throws {
        guard !busy else { throw CocoaError(.fileWriteUnknown) }
        busy = true; defer { busy = false }
        let document = session.document
        let committed = try await Task.detached { try SceneEditStore.write(document,to:storageURL) }.value
        session.markSaved(committed,expected:document); hasSaved = true; status = "Design saved separately from the scan."
    }
    private func image() {
        perform { exportFile = StudioFile(try controller.png()); exportType = .png; exportName = "Edited-design.png"; exporting = true }
    }
    private func checkOverlaps() {
        busy = true; let document = session.document,floor = story
        Task { @MainActor in
            defer { busy = false }
            let conflicts = await Task.detached { StudioPlacement.conflicts(in: document,story: floor) }.value
            if conflicts.isEmpty { status = "No object-envelope overlaps found on this floor." }
            else { error = "Envelope overlaps (up to 20 shown):\n"+conflicts.joined(separator: "\n")+"\nOriginal scan geometry is unchanged. Review intentional connections separately." }
        }
    }
    private func export(_ format: StudioExporter.Format) {
        guard !busy,exportTask == nil else { return }
        busy = true; exportProgress = 0
        let document = session.document,floor = story
        exportTask = Task { @MainActor in
            defer { busy = false; exportTask = nil }
            do {
                let data = try await StudioExporter.dataAsync(document,format:format,story:floor,progress:{ exportProgress = $0 })
                try Task.checkCancellation(); exportFile = StudioFile(data)
                let ext = format == .project ? "json" : format == .obj ? "zip" : format.rawValue
                exportType = UTType(filenameExtension: ext) ?? .data
                exportName = "Edited-design."+ext; exporting = true
            } catch is CancellationError { /* Cancellation produces no export or error alert. */ }
            catch { self.error = error.localizedDescription }
        }
    }
    private func importProject(_ result: Result<URL,Error>) {
        perform {
            let url = try result.get(),access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let imported = try SceneEditStore.read(url,source: session.document.source,id: session.document.sourceID) else { throw SceneEditDocument.Failure.invalid }
            try session.change { $0 = imported }; session.selectedID = nil; reset += 1
        }
    }
}

private struct StudioObjectFields: View {
    let item: SceneEditObject
    let catalogue: [SceneFurniture]
    let replace: (SceneFurniture) -> Void
    let update: (SceneEditObject) -> Void
    var body: some View {
        TextField("Name",text: field(\.name))
        Picker("Model",selection: Binding(get: { item.family },set: replace)) { ForEach(catalogue.contains(item.family) ? catalogue : catalogue+[item.family]) { Text($0.title).tag($0) } }
        HStack { number("X (m)",\.position.x); number("Y (m)",\.position.y); number("Z (m)",\.position.z) }
        HStack { number("Width (m)",\.size.x); number("Height / length (m)",\.size.y); number("Depth (m)",\.size.z) }
        TextField("Rotation (degrees)",value: Binding(get: { item.yaw*180 / .pi },set: { var next = item; next.yaw = $0 * .pi/180; update(next) }),format: .number)
        ColorPicker("Colour",selection: Binding(get: { Self.color(item.color) },set: { value in if let rgb = Self.rgb(value) { var next = item; next.color = rgb; next.colorSource = .user; update(next) } }),supportsOpacity: false)
        Text(AppLanguage.text(item.colorSource == .cameraSample ? "Camera-sampled base colour; material finish unverified" : item.colorSource == .user ? "Custom design colour" : "Display preset · no captured colour")).font(.caption2).foregroundStyle(.secondary)
        if let captured = item.capturedColor,item.colorSource != .cameraSample {
            Button("Restore captured colour") { var next = item; next.color = captured; next.colorSource = .cameraSample; update(next) }
        }
        Picker("Material",selection: field(\.finish)) { ForEach(SceneEditObject.Finish.allCases,id: \.self) { Text(AppLanguage.text($0.rawValue)).tag($0) } }
        Text(item.origin).font(.caption2).foregroundStyle(.secondary)
    }
    private func field<T>(_ path: WritableKeyPath<SceneEditObject,T>) -> Binding<T> { Binding(get: { item[keyPath: path] },set: { value in var next = item; next[keyPath: path] = value; update(next) }) }
    private func number(_ title: String,_ path: WritableKeyPath<SceneEditObject,Double>) -> some View {
        VStack(alignment: .leading,spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(title,value: field(path),format: .number.precision(.fractionLength(0...3)))
                .accessibilityLabel(title)
                #if os(iOS)
                .keyboardType(.numbersAndPunctuation)
                #endif
        }
    }
    static func color(_ p: TechnicalPoint3) -> Color { DS.materialPreviewColor(p) }
    static func rgb(_ value: Color) -> TechnicalPoint3? {
        #if os(iOS)
        let color = UIColor(value)
        var r: CGFloat = 0,g: CGFloat = 0,b: CGFloat = 0,a: CGFloat = 0
        guard color.getRed(&r,green: &g,blue: &b,alpha: &a) else { return nil }
        #else
        guard let color = NSColor(value).usingColorSpace(.sRGB) else { return nil }
        let r = color.redComponent,g = color.greenComponent,b = color.blueComponent
        #endif
        return .init(x: Double(r),y: Double(g),z: Double(b))
    }
}

private struct StudioExportPresentation:ViewModifier {
    @Binding var exporting:Bool
    let document:StudioFile?
    let type:UTType
    let name:String
    @Binding var error:String?
    func body(content:Content) -> some View {
        content.fileExporter(isPresented:$exporting,document:document,contentType:type,defaultFilename:name) { result in
            if case .failure(let failure) = result { error = failure.localizedDescription }
        }
    }
}

/// Store the builder rather than its constructed value. SwiftUI evaluates this
/// child body after the parent body returns, breaking nested menu stack growth.
struct StudioViewSection:View {
    private let content:()->AnyView
    init<Content:View>(@ViewBuilder content:@escaping ()->Content) {
        self.content = { AnyView(content()) }
    }
    var body:some View { content() }
}
private struct StudioModelMenu:View {
    let catalogue:[SceneFurniture]
    let disabled:Bool
    let onAdd:(SceneFurniture)->Void
    var body:some View {
        ForEach(catalogue) { family in Button(family.title) { onAdd(family) } }.disabled(disabled)
    }
}
