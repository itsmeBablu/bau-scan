import SwiftUI
import ImageIO

#if os(iOS)
struct RenovationNavigation: View {
    var refreshToken = 0
    @Binding var receivedProjectID:UUID?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RoomStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var workspace = RenovationWorkspace()
    @State private var googleAccount = TechnicalGoogleAIAccount.shared
    @State private var openProjectID: UUID?
    @State private var savedReference: ProjectReference?
    @State private var openingSavedScan = false
    @State private var initialLoading = true
    @State private var settings = false
    @State private var scanRequest:ProjectScanRequest?
    @State private var pendingCapture: PreparedProjectCapture?
    @State private var activeCapture: PreparedProjectCapture?
    @State private var creating = false
    @State private var projectName = ""
    @State private var projectQuery = ""
    @AppStorage("ui.projects.newest") private var sortNewest = true
    @AppStorage("ui.projects.layout") private var projectLayout = "list"
    @State private var renamingProject: RenovationProject?
    @State private var privacyProject: RenovationProject?
    @State private var sharingProject:RenovationProject?
    @AppStorage("renovation.onboarded") private var onboarded = false
    @State private var guide = false
    @State private var guidePage = 0
    #if DEBUG && targetEnvironment(simulator)
    @State private var screenshotOpened = false
    @State private var screenshotGallery = false
    #endif

    var body: some View {
        Group {
            if let id = openProjectID {
                ProjectChatWorkspace(projectID:id,savedReference:$savedReference,onScan:beginScan,onCapture:{ mode in beginCapture(mode,projectID:id) },onClose:{ openProjectID = nil })
                    #if DEBUG && targetEnvironment(simulator)
                    .onAppear { ScreenshotDestination.dashboard.appeared() }
                    #endif
            } else {
                navigation { projects }
            }
        }
        .task(id:refreshToken) {
            let target = receivedProjectID; receivedProjectID = nil
            await workspace.reloadAndWait(location:store.location)
            initialLoading = false
            if !BuildDistribution.isAppStore { await googleAccount.restore() }
            if let target,workspace.project(target) != nil { openProjectID = target }
            guide = !onboarded && target == nil
        }
        #if DEBUG && targetEnvironment(simulator)
        .onChange(of: workspace.catalogueRevision) {
            guard !screenshotOpened, let destination = ScreenshotDestination.requested,
                  let project = workspace.index.projects.first(where: { !$0.isUnsorted && $0.references.count == 2 }),
                  workspace.error == nil else { return }
            screenshotOpened = true
            switch destination {
            case .projects: destination.appeared()
            case .dashboard: openProjectID = project.id
            case .scanSetup: beginCapture(.house, projectID: project.id)
            case .gallery: screenshotGallery = true

            }
        }
        .sheet(isPresented: $screenshotGallery) {
            NavigationStack {
                DesignSystemGallery(dark: UserDefaults.standard.string(forKey: "ui.appearance") == "dark")
                    .onAppear { ScreenshotDestination.gallery.appeared() }
            }
        }
        #endif
        .onChange(of:store.records) { _,_ in refresh() }
        .onChange(of:store.houseRecords) { _,_ in refresh() }
        .onChange(of:scenePhase) { _,phase in if phase == .active { refresh() } }
        .onChange(of:store.location.documentsURL) { _,_ in refresh() }
        .sheet(isPresented:$settings,onDismiss:refresh) { SettingsView(includesProfile:true).environment(store) }
        .sheet(isPresented:$guide) { onboarding }
        .sheet(item:$privacyProject,onDismiss:refresh) { project in
            NavigationStack {
                ProjectPrivacyView(projectID:project.id).environment(store)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { privacyProject = nil } } }
            }
        }
        .sheet(item:$scanRequest,onDismiss:{ activeCapture = pendingCapture; pendingCapture = nil }) { request in
            ScanSetupSheet(workspace:workspace,projectID:request.projectID,mode:request.mode,defaultLocation:store.location) { pendingCapture = $0 }
                .id(request.id)
                .presentationDetents([.medium,.large])
                #if DEBUG && targetEnvironment(simulator)
                .onAppear { ScreenshotDestination.scanSetup.appeared() }
                #endif
        }
        .fullScreenCover(item:$activeCapture,onDismiss:refresh) { capture in
            ProjectCaptureView(mode:capture.mode,projectID:capture.projectID,store:store,workspace:workspace,preparedPersistence:capture.persistence,captureLocation:capture.location,onSaved:{ kind,id,library in
                attach(kind,id:id,library:library,projectID:capture.projectID,location:capture.location)
            })
        }
        .alert("New project",isPresented:$creating) {
            TextField("Project name",text:$projectName)
            Button("Create") { workspace.create(projectName); projectName = "" }
            Button("Cancel",role:.cancel) {}
        } message: { Text("A place, such as a flat or building address.") }
        .sheet(item:$sharingProject) { project in ProjectShareView(project:project,index:workspace.index,entries:workspace.entries,notesRoot:workspace.notesRoot) }
        .sheet(item:$renamingProject) { project in ProjectRenameSheet(project:project).environment(workspace) }
        .alert("Project library",isPresented:Binding(get:{ workspace.error != nil },set:{ if !$0 { workspace.error = nil } })) {
            Button("OK") { workspace.error = nil }
        } message: { Text(workspace.error ?? "") }
        .overlay {
            if initialLoading { DWalkStartupView() }
            else if openingSavedScan || workspace.loading { DWalkLoadingView(title:"Opening scan…") }
        }
        .environment(workspace)
    }
    private func refresh() { Task { await workspace.reload(location:store.location) } }
    private func attach(_ kind: ProjectReference.Kind,id: UUID,library: String,projectID:UUID?,location:StorageLocation) {
        openingSavedScan = true
        Task {
            defer { openingSavedScan = false }
            await workspace.reloadAndWait(location:location)
            let reference = ProjectReference(kind:kind,itemID:id,library:library)
            if let projectID {
                workspace.assign(reference,to:projectID)
                guard workspace.project(projectID)?.references.contains(reference) == true else { return }
            }
            guard workspace.destination(reference) != nil else { return }
            openProjectID = projectID ?? workspace.index.projects.first(where:{ $0.references.contains(reference) })?.id
            savedReference = reference
        }
    }
    private func navigation<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar { ToolbarItem(placement:.topBarTrailing) {
                    Button { settings = true } label: {
                        GoogleProfileAvatarView(url:googleAccount.signedIn ? googleAccount.avatarURL : nil,size:DS.IconSize.medium.rawValue) {
                            Image(systemName:"person.crop.circle")
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Profile")
                } }
                .navigationDestination(for:ProjectReference.self) { reference in
                    if let entry = workspace.destination(reference) { RenovationItemDestination(entry:entry) }
                    else { ContentUnavailableView("Item unavailable",systemImage:"icloud.slash",description:Text("Reconnect its library to open this item. Your project reference has been kept.")) }
                }
        }
    }
    private func beginCapture(_ mode:ScanMode,projectID:UUID) {
        workspace.currentProjectID = projectID
        scanRequest = ProjectScanRequest(projectID:projectID,mode:mode)
    }
    private func beginScan() { scanRequest = ProjectScanRequest(projectID:workspace.currentProjectID,mode:.house) }
    private var visibleProjects:[RenovationProject] {
        workspace.index.projects.filter {
            (!$0.isUnsorted || !$0.references.isEmpty || !$0.notes.isEmpty || $0.details != nil || FileManager.default.fileExists(atPath:workspace.notesRoot.appendingPathComponent("Projects").appendingPathComponent($0.id.uuidString).path)) &&
            (projectQuery.isEmpty || ($0.isUnsorted ? AppLanguage.text("Unsorted") : $0.name).localizedCaseInsensitiveContains(projectQuery))
        }.sorted {
            if sortNewest, $0.modifiedAt != $1.modifiedAt { return $0.modifiedAt > $1.modifiedAt }
            let comparison = $0.name.localizedStandardCompare($1.name)
            return comparison == .orderedSame ? $0.id.uuidString < $1.id.uuidString : comparison == .orderedAscending
        }
    }
    private var projects: some View {
        Group {
            if projectLayout == "list" {
                ScrollView {
                    LazyVStack(spacing:DS.Spacing.m) {
                        ForEach(visibleProjects) { project in
                            projectLink(project,card:false)
                                .frame(maxWidth:.infinity,alignment:.leading)
                                .dsLibraryCard()
                        }
                        if visibleProjects.isEmpty { projectEmptyState }
                    }.padding(DS.Spacing.l)
                }
            } else {
                ScrollView {
                    VStack(spacing:DS.Spacing.l) {
                            if visibleProjects.isEmpty { projectEmptyState }
                        LazyVGrid(columns: DS.libraryColumns(compact: sizeClass == .compact, textSize: textSize,
                                                            minimumWidth: DS.Size.projectCardMinimumWidth), spacing: DS.Spacing.l) {
                            ForEach(visibleProjects) { projectLink($0,card:true) }
                        }
                    }.padding(DS.Spacing.l)
                }
            }
        }.navigationTitle("Projects").searchable(text:$projectQuery,prompt:"Search projects")
            .toolbar { ToolbarItemGroup(placement:.topBarLeading) {
                Menu("View options",systemImage:"line.3.horizontal.decrease") {
                    Picker("Layout",selection:$projectLayout) { Label("Grid",systemImage:"square.grid.2x2").tag("grid"); Label("List",systemImage:"list.bullet").tag("list") }
                    Toggle("Newest first",isOn:$sortNewest)
                }
            } }
            .safeAreaInset(edge:.bottom,alignment:.trailing) {
                Button { creating = true } label: {
                    Label("Add Project",systemImage:"plus")
                        .font(.body.weight(.light))
                        .padding(.horizontal,DS.Spacing.l).padding(.vertical,DS.Spacing.m)
                }
                .buttonStyle(.plain)
                .liquidGlass(cornerRadius:28)
                .padding(.trailing,DS.Spacing.l).padding(.bottom,DS.Spacing.s)
            }
            .refreshable { await workspace.reload(location:store.location) }
    }
    private var projectEmptyState:some View {
        ContentUnavailableView {
            Label(LocalizedStringKey(projectQuery.isEmpty ? "Your projects" : "No matching projects"),systemImage:"folder")
        } description: { Text("Keep scans, designs and survey notes together.") }
        actions: { if projectQuery.isEmpty {
            Button("Create a project") { creating = true }
        } }
    }
    private func projectLink(_ project:RenovationProject,card:Bool) -> some View {
        Button { openProjectID = project.id } label: {
            ProjectSummary(project:project,workspace:workspace,card:card)
                .contentShape(Rectangle())
        }
            .accessibilityIdentifier("project.open.\(project.id.uuidString)")
            .dsLibraryButton()
            .contextMenu {
                Button("Share entire project",systemImage:"square.and.arrow.up") { sharingProject = project }.disabled(project.isUnsorted)
                if !project.isUnsorted {
                    Button("Rename",systemImage:"pencil") { renamingProject = project }
                }
                Button("Move project to Bin",systemImage:"trash",role:.destructive) { privacyProject = project }
            }
    }
    private var onboarding: some View {
        NavigationStack {
            VStack(spacing:24) {
                Image(systemName:["folder","viewfinder","ruler"][guidePage]).dsIcon(.hero).accessibilityHidden(true)
                Text(LocalizedStringKey(["Create a project","Scan your space","Review and verify"][guidePage])).font(.title).multilineTextAlignment(.center)
                Text(LocalizedStringKey(["Group a building's scans, designs, photos and notes in one place.","Choose House or Technik room. Your original scan stays separate from design edits.","Check important dimensions before sharing a report. Capture-derived data is device validation pending."][guidePage])).multilineTextAlignment(.center)
                Button(guidePage == 2 ? "Get started" : "Next") { if guidePage < 2 { guidePage += 1 } else { onboarded = true; guide = false } }.dsProminentControl()
            }.padding(28).navigationTitle("Welcome")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Skip") { onboarded = true; guide = false } } }
        }.interactiveDismissDisabled()
    }
}


/// A presentation owns an explicit context; environment modifiers on the
/// presenting list do not supply dependencies to sibling full-screen covers.
struct ProjectCaptureView: View {
    let mode: ScanMode
    let projectID: UUID?
    @State private var store: RoomStore
    let workspace: RenovationWorkspace
    var preparedPersistence: CapturePersistence? = nil
    let onSaved: (ProjectReference.Kind,UUID,String) -> Void
    init(mode:ScanMode,projectID:UUID?,store:RoomStore,workspace:RenovationWorkspace,preparedPersistence:CapturePersistence? = nil,captureLocation:StorageLocation? = nil,onSaved:@escaping (ProjectReference.Kind,UUID,String)->Void) {
        self.mode = mode; self.projectID = projectID; self.workspace = workspace
        self.preparedPersistence = preparedPersistence; self.onSaved = onSaved
        if let captureLocation,captureLocation != store.location {
            let scoped = RoomStore(location:captureLocation,allowsCloud:false); scoped.reload()
            _store = State(initialValue:scoped)
        } else { _store = State(initialValue:store) }
    }
    var body: some View {
        Group {
            if mode == .technicalRoom {
                TechnicalRoomScanView(voiceProjectID:projectID,workspace:workspace,preparedPersistence:preparedPersistence,onSaved:{ onSaved(.technicalRoom,$0,"local") })
            } else {
                ScanView(mode:mode,voiceProjectID:projectID,workspace:workspace,preparedPersistence:preparedPersistence,onSaved:{ onSaved(mode == .house ? .house : .room,$0.id,store.isCloud ? "icloud" : "local") })
            }
        }
        .environment(store)
        .environment(workspace)
        .projectPreferenceScope(projectID.map { workspace.project($0)?.details?.preferences ?? .init() })
    }
}


#endif

struct ProjectSummary: View {
    let project: RenovationProject
    let workspace: RenovationWorkspace
    var card = false
    private var primary: ProjectLibraryEntry? {
        let entries = project.references.compactMap(workspace.entry).sorted { $0.date > $1.date }
        return entries.first { $0.reference.kind == .house } ?? entries.first { $0.reference.kind == .room }
    }
    @State private var received = false
    var body: some View {
        Group {
            if card {
                VStack(alignment:.leading,spacing:10) { cover; labels }
                    .dsLibraryCard()
            } else { HStack { cover; labels } }
        }.task(id:project.id.uuidString+workspace.notesRoot.path) {
            let root = workspace.notesRoot,id = project.id
            do {
                let value = try await BackgroundWork.run { try ProjectReceiptStore.read(root:root,id:id) != nil }
                guard !Task.isCancelled else { return }; received = value
            } catch { received = false }
        }
    }
    private var cover:some View { ProjectCover(url:primary?.url.appendingPathComponent("thumbnail.png"),size:card ? 140 : 72) }
    private var labels:some View {
            VStack(alignment:.leading) {
                if received { Label("Received",systemImage:"arrow.down.circle").font(.caption).foregroundStyle(.secondary) }
                Text(project.isUnsorted ? AppLanguage.text("Unsorted") : project.name).font(.headline)
                Text(String(project.references.count)+" "+AppLanguage.text("Scans & designs")).font(.subheadline).foregroundStyle(.secondary)
                Text(project.modifiedAt,style:.date).font(.caption2).foregroundStyle(.tertiary)
                if let primary,let area = primary.area {
                    Text(AppLanguage.text("Primary plan")+": "+String(primary.roomCount)+" · "+MeasurementFormat.squareMeters(area)).font(.caption).foregroundStyle(.secondary)
                }
            }
    }
}

struct ProjectCover: View {
    @Environment(\.colorScheme) private var colorScheme
    let url: URL?
    var size:CGFloat = 72
    var technicalPackageURL:URL? = nil
    var expands = false
    var detailedPlan = false
    @State private var image: CGImage?
    var body: some View {
        Group {
            if let image {
                if technicalPackageURL == nil,colorScheme == .dark { Image(decorative:image,scale:1).resizable().scaledToFit().colorInvert() }
                else { Image(decorative:image,scale:1).resizable().scaledToFit() }
            }
            else { Image(systemName:"square.split.bottomrightquarter").font(.title2).foregroundStyle(.secondary) }
        }.frame(maxWidth:expands ? .infinity : size).frame(height:size).background(technicalPackageURL == nil ? (colorScheme == .dark ? Color.black : Color.white) : DS.ColorToken.card.color,in:RoundedRectangle(cornerRadius:DS.Radius.small))
            .task(id:(url?.path ?? "")+String(detailedPlan)+String(colorScheme == .dark)) {
                image = nil
                if let technicalPackageURL,let mesh = try? await TechnicalMeshPreviewCache.shared.image(packageURL:technicalPackageURL,dark:colorScheme == .dark) {
                    guard !Task.isCancelled else { return }; image = mesh; return
                }
                guard let url else { return }
                let detailed = detailedPlan
                let decoded = await Task.detached { () -> CGImage? in
                    if detailed {
                        let package = url.deletingLastPathComponent()
                        let house:House?
                        if package.pathExtension == "housescan" { house = try? HousePackage.readHouse(from:package) }
                        else if package.pathExtension == "roomscan",let plan = try? RoomPackage.readPlan(from:package) { house = House(room:plan) }
                        else { house = nil }
                        if let house {
                            var renderer = PlanRenderer()
                            renderer.options.mode = .fill
                            renderer.options.showOpeningDimensions = false
                            let shown = house.stories.first.map { House(id:house.id,name:house.name,stories:[$0]) } ?? house
                            if let rendered = renderer.image(shown,pageSize:CGSize(width:900,height:600),pixelScale:2) { return rendered }
                        }
                    }
                    guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil as CGImage? }
                    guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:detailed ? 1800 : 512] as CFDictionary) else { return nil }
                    guard let gray = CGContext(data:nil,width:thumbnail.width,height:thumbnail.height,bitsPerComponent:8,bytesPerRow:thumbnail.width,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { return thumbnail }
                    gray.draw(thumbnail,in:CGRect(x:0,y:0,width:thumbnail.width,height:thumbnail.height))
                    return gray.makeImage()
                }.value
                guard !Task.isCancelled else { return }
                image = decoded
            }
    }
}

struct ProjectEntryRow: View {
    let entry: ProjectLibraryEntry
    var openAsDesign = false
    var card = false
    var layoutPreview = false
    var previewHeight:CGFloat = 170
    @Environment(RenovationWorkspace.self) private var workspace
    @Environment(\.locale) private var locale
    @State private var renaming = false
    @State private var organizing = false
    @State private var exporting = false
    @State private var removing = false
    @State private var name = ""
    var body: some View {
        NavigationLink(value:openAsDesign ? designReference : entry.reference) { entryContent }
        .contextMenu {
            if !entry.isDesign {
                Button("Export",systemImage:"square.and.arrow.up") { exporting = true }
                if let project = workspace.index.projects.first(where:{ $0.references.contains(entry.reference) }) {
                    NavigationLink { ProjectQuantitiesView(projectID:project.id,reference:entry.reference) } label: { Label("Measurement report",systemImage:"ruler") }
                }
            }
            if !entry.isDesign { Button("Edit organization",systemImage:"building.2") { organizing = true } }
            Button("Rename") { name = workspace.title(entry,locale:locale); renaming = true }
            Button("Duplicate") { Task { await workspace.duplicate(entry) } }
            NavigationLink("Open in Studio",value:designReference)
            moveToProjectMenu
            ShareLink(item:entry.url) { Label("Share",systemImage:"square.and.arrow.up") }
            Button("Delete",systemImage:"trash",role:.destructive) { removing = true }
        }
        .alert("Rename",isPresented:$renaming) {
            TextField("Name",text:$name)
            Button("Save") { workspace.rename(entry,to:name) }
            Button("Cancel",role:.cancel) {}
        } message: { Text("This name is stored in the project index. The original scan stays unchanged.") }
        .sheet(isPresented:$organizing) {
            ScanOrganizationEditor(entry:entry,organization:workspace.index.scanOrganization?[entry.id]).environment(workspace)
        }
        .sheet(isPresented:$exporting) {
            ProjectScanExportSheet(entry:workspace.localizedEntry(entry,locale:locale))
                .environment(RoomStore(location:.init(kind:entry.reference.library == "icloud" ? .iCloud : .local,documentsURL:entry.root),allowsCloud:false))
                .projectPreferenceScope(workspace.index.projects.first(where:{ $0.references.contains(entry.reference) })?.details?.preferences)
        }
        .confirmationDialog("Delete saved item?",isPresented:$removing,titleVisibility:.visible) {
            Button("Delete",role:.destructive) { Task { await workspace.remove(entry,permanentlyDelete:true) } }
            Button("Cancel",role:.cancel) {}
        } message: { Text("The scan package, its photos and matching Studio design will be permanently deleted. Shared project notes and exports remain.") }
    }
    private var moveToProjectMenu:some View {
        Menu("Move to project") {
            ForEach(workspace.index.projects) { project in
                Button { workspace.assign(entry.reference,to:project.id) } label: {
                    Text(project.isUnsorted ? AppLanguage.text("Unsorted",locale:locale) : project.name)
                }
            }
        }
    }
    @ViewBuilder private var entryContent:some View {
            if layoutPreview {
                if card {
                    VStack(alignment:.leading,spacing:8) {
                        ProjectCover(url:coverURL,size:previewHeight,technicalPackageURL:entry.reference.kind == .technicalRoom ? entry.url : nil,expands:true,detailedPlan:previewHeight > 200)
                            .padding(8)
                            .overlay(RoundedRectangle(cornerRadius:DS.Radius.card).strokeBorder(.secondary.opacity(0.15)))
                        Text(workspace.title(entry,locale:locale)).font(.subheadline.weight(.medium)).lineLimit(2)
                        layoutMetrics
                    }.foregroundStyle(.primary).frame(maxWidth:.infinity,alignment:.leading)
                } else {
                    HStack(spacing:14) {
                        ProjectCover(url:coverURL,size:76,technicalPackageURL:entry.reference.kind == .technicalRoom ? entry.url : nil)
                        VStack(alignment:.leading,spacing:5) {
                            Text(workspace.title(entry,locale:locale)).font(.body.weight(.medium)).lineLimit(2)
                            layoutMetrics
                            Text(entry.date,style:.date).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer(minLength:0)
                        Image(systemName:"chevron.right").font(.caption.weight(.regular)).foregroundStyle(.tertiary)
                    }.padding(.vertical,4).foregroundStyle(.primary).contentShape(Rectangle())
                }
            } else if card {
                VStack(alignment:.leading,spacing:8) {
                    if openAsDesign || entry.isDesign { ProjectStudioCover(entry:entry) }
                    else { ProjectCover(url:coverURL,size:130,technicalPackageURL:entry.reference.kind == .technicalRoom ? entry.url : nil).frame(maxWidth:.infinity) }
                    Text(workspace.title(entry,locale:locale)).font(.headline).lineLimit(2)
                    ViewThatFits(in:.horizontal) {
                        HStack(spacing:6) {
                            Text(String(entry.roomCount)+" "+AppLanguage.text("Rooms"))
                            if let area = entry.area { Text(verbatim:"·"); Text(MeasurementFormat.squareMeters(area)) }
                        }
                        VStack(alignment:.leading,spacing:2) {
                            Text(String(entry.roomCount)+" "+AppLanguage.text("Rooms"))
                            if let area = entry.area { Text(MeasurementFormat.squareMeters(area)) }
                        }
                    }.font(.caption).foregroundStyle(.secondary)
                    Text(entry.date,style:.date).font(.caption2).foregroundStyle(.tertiary)
                }.dsLibraryCard()
            } else {
            HStack {
                Image(systemName:entry.isDesign ? "square.stack.3d.up" : entry.reference.kind == .technicalRoom ? "wrench.and.screwdriver" : "house")
                VStack(alignment:.leading) { Text(workspace.title(entry,locale:locale)); Text(entry.date,style:.date).font(.caption).foregroundStyle(.secondary) }
            }
            }

    }
    private var layoutMetrics:some View {
        Text([String(entry.roomCount)+" "+AppLanguage.text("Rooms",locale:locale),entry.area.map { MeasurementFormat.squareMeters($0,locale:locale) }].compactMap { $0 }.joined(separator:" · "))
            .font(.caption).foregroundStyle(.secondary)
    }
    private var coverURL:URL {
        if !entry.isDesign { return entry.url.appendingPathComponent("thumbnail.png") }
        let location = StorageLocation(kind:.local,documentsURL:entry.root)
        let source = entry.reference.kind == .designHouse ? location.housePackageURL(for:entry.reference.itemID) : entry.reference.kind == .designRoom ? location.packageURL(for:entry.reference.itemID) : entry.root.appendingPathComponent("TechnicalRooms/\(entry.reference.itemID.uuidString).technicalroom")
        return source.appendingPathComponent("thumbnail.png")
    }
    private var designReference: ProjectReference { .init(kind:entry.reference.kind == .house ? .designHouse : entry.reference.kind == .room ? .designRoom : entry.isDesign ? entry.reference.kind : .designTechnical,itemID:entry.reference.itemID,library:entry.reference.library) }
}

#if os(iOS)
/// Flatten the approved light SF glyphs into template images so native tab
/// selection cannot substitute a filled symbol. UIKit still owns glass/gestures.
@MainActor private enum ProjectTabOutline {
    static let images:[UIImage] = [DS.Symbol.project,DS.Symbol.house,DS.Symbol.technical,DS.Symbol.studio,DS.Symbol.settings].map { name in
        let configuration = UIImage.SymbolConfiguration(pointSize:22,weight:.light,scale:.medium)
        guard let symbol = UIImage(systemName:name,withConfiguration:configuration) else { return UIImage() }
        return UIGraphicsImageRenderer(size:CGSize(width:26,height:26)).image { _ in
            let scale = min(24/symbol.size.width,24/symbol.size.height)
            let size = CGSize(width:symbol.size.width*scale,height:symbol.size.height*scale)
            symbol.withTintColor(.black,renderingMode:.alwaysOriginal).draw(in:CGRect(x:(26-size.width)/2,y:(26-size.height)/2,width:size.width,height:size.height))
        }.withRenderingMode(.alwaysTemplate)
    }
}

/// A project owns independent navigation stacks for its five working areas.
struct ProjectChatWorkspace: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(RoomStore.self) private var store
    @Environment(RenovationWorkspace.self) private var workspace
    let projectID: UUID
    @Binding var savedReference: ProjectReference?
    @State private var selectedTab = 0
    @State private var compactBar = false
    @AppStorage("ui.studioLibrary.layout") private var studioLayout = "grid"
    @State private var sharingProject:RenovationProject?
    @State private var paths = (0..<5).map { _ in NavigationPath() }
    var onScan: () -> Void
    var onCapture: (ScanMode) -> Void
    var onClose: () -> Void
    private var entries: [ProjectLibraryEntry] {
        workspace.project(projectID)?.references.compactMap(workspace.entry) ?? []
    }
    var body: some View {
        TabView(selection:$selectedTab) {
            Tab(value:0) { workspacePage(0) } label: { nativeTabLabel("Project",index:0) }
            Tab(value:1) { workspacePage(1) } label: { nativeTabLabel("House",index:1) }
            Tab(value:2) { workspacePage(2) } label: { nativeTabLabel("Technik",index:2) }
            Tab(value:3) { workspacePage(3) } label: { nativeTabLabel("Studio",index:3) }
            Tab(value:4) { workspacePage(4) } label: { nativeTabLabel("Settings",index:4) }
        }
        .modifier(ProjectTabScrollBehavior())
        .onChange(of:selectedTab) { _,_ in compactBar = false }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden()
        .onAppear { workspace.currentProjectID = projectID }
        .onChange(of:savedReference,initial:true) { _,reference in
            guard let reference else { return }
            selectedTab = reference.kind == .technicalRoom ? 2 : 1
            paths[selectedTab] = NavigationPath([reference])
            savedReference = nil
        }
        .projectPreferenceScope(workspace.project(projectID)?.details?.preferences ?? .init())
        .sheet(item:$sharingProject) { project in
            ProjectShareView(project:project,index:workspace.index,entries:workspace.entries,notesRoot:workspace.notesRoot)
        }
    }
    private func nativeTabLabel(_ title:LocalizedStringKey,index:Int) -> some View {
        Image(uiImage:ProjectTabOutline.images[index])
            .renderingMode(.template)
            .accessibilityLabel(title)
    }
    @ViewBuilder private func workspacePage(_ index:Int) -> some View {
        switch index {
        case 0: projectStack("Project",index:0) { RenovationProjectPage(projectID:projectID,onScan:startScan,onRescanRoom:{ onCapture(.room) }) }
        case 1: projectStack("House",index:1) { scanCards(mode:.house) }
        case 2: projectStack("Technik",index:2) { scanCards(mode:.technicalRoom) }
        case 3:
            projectStack("Studio",index:3) {
                ScrollView {
                    VStack(alignment:.leading,spacing:DS.Spacing.l) {
                        NavigationLink("Building 3D model") { AcceptedProjectBuildingView(root:workspace.notesRoot,projectID:projectID) }
                        ForEach([false,true],id:\.self) { technical in
                            let designs = entries.filter { $0.isDesign && ($0.reference.kind == .designTechnical) == technical }
                            let sources = studioSources.filter { ($0.reference.kind == .technicalRoom) == technical }
                            if !designs.isEmpty || !sources.isEmpty {
                                Text(technical ? "Technik" : "House").font(.title2.weight(.semibold))
                                if !designs.isEmpty {
                                    Text("Saved Studio designs").font(.headline)
                                    cards(designs)
                                }
                                cards(sources,studio:true)
                            }
                        }
                    }.padding(DS.Spacing.l)
                }
            }
        default: projectStack("Settings",index:4) { ProjectDetailsEditor(projectID:projectID,settings:true) }
        }
    }
    private func projectStack<Content: View>(_ title: LocalizedStringKey,index:Int, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack(path:$paths[index]) {
            content()
                .background(ProjectBarAnimator(compact:compactBar,hidden:!paths[index].isEmpty).frame(width:0,height:0))
                .onScrollGeometryChange(for:CGFloat.self) { $0.contentOffset.y+$0.contentInsets.top } action: { old,new in
                    guard index == selectedTab,abs(new-old) > 0.5 else { return }
                    if new < 20 || new < old { compactBar = false }
                    else if new > old { compactBar = true }
                }
                .navigationTitle(title)
                .animation(.smooth(duration:0.3),value:paths[index].count)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button("Projects", systemImage: "chevron.left", action:onClose) }
                    if index == 0,let project = workspace.project(projectID),!project.isUnsorted {
                        ToolbarItem(placement:.topBarTrailing) {
                            Button("Export",systemImage:"square.and.arrow.up") { sharingProject = project }
                        }
                    }
                    if index == 3 {
                        ToolbarItem(placement:.topBarTrailing) {
                            Menu {
                                Picker("Layout",selection:$studioLayout) {
                                    Label("Grid",systemImage:"square.grid.2x2").tag("grid")
                                    Label("List",systemImage:"list.bullet").tag("list")
                                    Label("Full width",systemImage:"rectangle").tag("fullWidth")
                                }
                            } label: { Image(systemName:studioLayout == "grid" ? "square.grid.2x2" : studioLayout == "list" ? "list.bullet" : "rectangle") }
                            .accessibilityLabel("View options")
                        }
                    }
                }
                .navigationDestination(for: ProjectReference.self) { reference in
                    if let entry = workspace.destination(reference) { RenovationItemDestination(entry: entry) }
                    else { ContentUnavailableView("Item unavailable", systemImage: "icloud.slash", description: Text("Reconnect its library to open this item. Your project reference has been kept.")) }
                }
        }
    }
    private func cards(_ values: [ProjectLibraryEntry], studio: Bool = false) -> some View {
        let columns = studioLayout != "grid" || textSize.isAccessibilitySize ? [GridItem(.flexible())] :
            UIDevice.current.userInterfaceIdiom == .phone ? [GridItem(.flexible()),GridItem(.flexible())] : DS.libraryColumns(compact:sizeClass == .compact,textSize:textSize)
        return LazyVGrid(columns:columns,spacing:DS.Spacing.l) {
            ForEach(values) { entry in
                VStack(alignment:.leading,spacing:DS.Spacing.s) {
                    if let organization = workspace.organization(for:entry.reference) ?? workspace.organization(for:sourceReference(entry.reference)) {
                        HStack {
                            if let level = organization.level {
                                DSFloorNumberBadge(level:level)
                                Text(workspace.floorName(level,projectID:projectID,locale:AppLanguage.locale)).font(.caption).foregroundStyle(.secondary)
                            } else { Text(organization.levelName(locale:AppLanguage.locale)).font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                    ProjectEntryRow(entry:entry,openAsDesign:studio,card:studioLayout != "list")
                        .frame(maxWidth:.infinity,alignment:.leading)
                        .modifier(StudioListCard(enabled:studioLayout == "list"))
                        .dsLibraryButton()
                }
            }
        }
    }
    private func sourceReference(_ reference:ProjectReference) -> ProjectReference {
        let kind:ProjectReference.Kind = reference.kind == .designHouse ? .house : reference.kind == .designRoom ? .room : reference.kind == .designTechnical ? .technicalRoom : reference.kind
        return .init(kind:kind,itemID:reference.itemID,library:reference.library)
    }
    private func scanCards(mode: ScanMode) -> some View {
        ProjectScanLibraryView(projectID:projectID,technical:mode == .technicalRoom,onScan:{ onCapture(mode) })
    }
    private var studioSources:[ProjectLibraryEntry] {
        entries.filter { source in
            !source.isDesign && !entries.contains { design in
                design.isDesign && design.reference == source.reference.designReference
            }
        }
    }
    private func startScan() { workspace.currentProjectID = projectID; onScan() }
}

#endif

struct RenovationItemDestination: View {
    let entry: ProjectLibraryEntry
    @Environment(RenovationWorkspace.self) private var workspace
    @Environment(RoomStore.self) private var libraryStore
    @Environment(\.locale) private var locale
    @State private var libraryLoaded = false
    @State private var itemStore: RoomStore
    @State private var design: SceneEditDocument?
    @State private var error: String?
    init(entry: ProjectLibraryEntry) {
        self.entry = entry
        _itemStore = State(initialValue:RoomStore(location:.init(kind:entry.reference.library == "icloud" ? .iCloud : .local,documentsURL:entry.root),allowsCloud:false))
    }
    var body: some View {
        Group {
            if let error { ContentUnavailableView(error,systemImage:"exclamationmark.triangle") }
            else if let design { StudioProjectView(seed:design,storageRoot:entry.root) }
            else if entry.isDesign { DWalkLoadingView(title:"Opening design…") }
            else if !libraryLoaded { DWalkLoadingView(title:"Opening scan…") }
            else if entry.reference.kind == .house, let r = itemStore.houseRecords.first(where:{ $0.id == entry.reference.itemID }) { HouseDetailView(record:r,displayName:workspace.title(entry,locale:locale)).environment(itemStore) }
            else if entry.reference.kind == .room, let r = itemStore.records.first(where:{ $0.id == entry.reference.itemID }) { RoomDetailView(record:r,displayName:workspace.title(entry,locale:locale)).environment(itemStore) }
            else if entry.reference.kind == .technicalRoom { TechnicalStoredRoomView(id:entry.reference.itemID,library:TechnicalRoomLibraryStore(root:entry.root.appendingPathComponent("TechnicalRooms"))) }
            else { ContentUnavailableView("Item unavailable",systemImage:"folder.badge.questionmark") }
        }.scanWorkspaceFocus().onDisappear { Task { await workspace.reload(location:libraryStore.location) } }.task {
            guard entry.isDesign else {
                if entry.reference.kind != .technicalRoom { itemStore.reload() }
                libraryLoaded = true
                return
            }
            do {
                design = try await Task.detached {
                    let source: SceneEditDocument.Source = entry.reference.kind == .designHouse ? .house : entry.reference.kind == .designRoom ? .room : .technical
                    if let saved = try SceneEditStore.read(SceneEditStore.url(root:entry.root,source:source,id:entry.reference.itemID),source:source,id:entry.reference.itemID) { return saved }
                    if source == .technical { return try SceneEditDocument.technical(TechnicalRoomPackage.read(from:entry.url)) }
                    if source == .house {
                        var value = SceneEditDocument.seed(house:try HousePackage.readHouse(from:entry.url),source:.house,id:entry.reference.itemID,scans:try HousePackage.readStructure(from:entry.url)?.rooms ?? [])
                        value.includeRadiators(try HousePackage.readRadiators(from:entry.url)?.radiators ?? []); return value
                    }
                    return .seed(house:House(room:try RoomPackage.readPlan(from:entry.url)),source:.room,id:entry.reference.itemID,scans:try RoomPackage.readScan(from:entry.url).map { [$0] } ?? [])
                }.value
            } catch { self.error = error.localizedDescription }
        }
    }
}

#if os(iOS)
private struct ProjectTabScrollBehavior:ViewModifier {
    func body(content:Content) -> some View {
        if #available(iOS 26,*) { content.tabBarMinimizeBehavior(.never) }
        else { content }
    }
}
private struct StudioListCard:ViewModifier {
    let enabled:Bool
    @ViewBuilder func body(content:Content) -> some View {
        if enabled { content.dsLibraryCard() } else { content }
    }
}
#endif

#if os(iOS)
private struct ProjectBarAnimator:UIViewControllerRepresentable {
    var compact:Bool
    var hidden:Bool
    func makeUIViewController(context:Context) -> UIViewController { UIViewController() }
    func updateUIViewController(_ controller:UIViewController,context:Context) {
        DispatchQueue.main.async {
            guard let bar = (controller.tabBarController ?? controller.parent?.tabBarController)?.tabBar else { return }
            let reduced = UIAccessibility.isReduceMotionEnabled
            UIView.animate(withDuration:reduced ? 0 : 0.3,delay:0,options:[.beginFromCurrentState,.allowUserInteraction,.curveEaseInOut]) {
                bar.transform = hidden ? .identity : CGAffineTransform(scaleX:compact ? 0.86 : 1,y:compact ? 0.88 : 1)
            }
        }
    }
}
#endif
