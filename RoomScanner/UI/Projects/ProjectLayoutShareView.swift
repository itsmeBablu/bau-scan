import SwiftUI
import UniformTypeIdentifiers

struct ProjectLayoutShareView: View {
    let projectID: UUID
    let projectName: String
    let root: URL
    var entries: [ProjectLibraryEntry] = []
    var project: RenovationProject? = nil
    var index: ProjectIndex? = nil

    var body: some View {
        ProjectExportSheetContent(
            projectID: projectID,
            projectName: projectName,
            root: root,
            entries: entries,
            project: project,
            index: index
        ) {
            EmptyView()
        }
        .navigationTitle("Export")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

struct ProjectExportSheetContent<TopContent: View>: View {
    let projectID: UUID
    let projectName: String
    let root: URL
    var entries: [ProjectLibraryEntry] = []
    var project: RenovationProject? = nil
    var index: ProjectIndex? = nil
    @ViewBuilder var topContent: () -> TopContent

    @State private var selectedItems: Set<ProjectLayoutExporter.ExportItem> = [.pdf]
    @State private var revision: ProjectLayoutRevision?
    @State private var usingAcceptedRevision = true
    @State private var loadedProject: RenovationProject?
    @State private var loadedIndex: ProjectIndex?
    @State private var selectedFloors = Set<UUID>()
    @State private var photoCount = 0
    @State private var file: URL?
    @State private var fileSizeBytes: Int64?
    @State private var error: String?
    @State private var busy = false
    @State private var scratch: URL?
    @State private var includeSourceMeshes = false
    @State private var includeSectionSheets = true
    @State private var customSectionCuts:[UUID:Segment2D] = [:]
    @State private var savingZIP = false
    @State private var pendingInvalidation = false
    @State private var requestID = UUID()

    @Environment(\.locale) private var locale
    @Environment(\.projectPreferences) private var preferences
    @AppStorage("project.sheet.width") private var sheetWidth = 842.0
    @AppStorage("project.sheet.height") private var sheetHeight = 595.0
    @AppStorage("project.sheet.scale") private var sheetScale = 0.0
    @AppStorage("project.sheet.margin") private var sheetMargin = 30.0
    @AppStorage("measurementUnit") private var appUnit: MeasurementUnit = .meters

    private var needsFloors: Bool {
        selectedItems.contains(where: \.isFloorContent)
    }

    private var hasModelSelection: Bool {
        selectedItems.contains(.usdz) || selectedItems.contains(.usdc) || selectedItems.contains(.obj)
    }

    private var canExport: Bool {
        guard !busy, !selectedItems.isEmpty else { return false }
        if needsFloors, (revision == nil || selectedFloors.isEmpty) { return false }
        if selectedItems.contains(.photos), loadedProject == nil { return false }
        return true
    }

    private var exportFilenameSuffix: String {
        if selectedItems == [.photos] { return "-Photos.zip" }
        let ordered = ProjectLayoutExporter.ExportItem.allCases.filter { selectedItems.contains($0) && $0.isFloorContent }
        if ordered.count == 1, let single = ordered.first {
            return "-" + single.folderName + ".zip"
        }
        if ordered.count == 2 {
            return "-" + ordered[0].folderName + "-" + ordered[1].folderName + ".zip"
        }
        return "-Export.zip"
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                topContent()
                presetSection
                ForEach(ProjectLayoutExporter.ExportItem.Group.allCases) { group in
                    formatGroupSection(group)
                }
                if needsFloors, let revision {
                    floorsSection(revision)
                    if selectedItems.contains(.pdf),revision.floors.contains(where:{selectedFloors.contains($0.id) && $0.envelope != nil}) {
                        sectionOptions(revision)
                    }
                }
            }
            .formStyle(.grouped)
            .disabled(busy)

            Divider()
            footer
        }
        .task(id: projectID.uuidString + root.path) {
            await loadProjectState()
        }
        .onChange(of:sheetWidth) { _,_ in invalidatePreparedFile() }
        .onChange(of:sheetHeight) { _,_ in invalidatePreparedFile() }
        .onChange(of:sheetScale) { _,_ in invalidatePreparedFile() }
        .onChange(of:sheetMargin) { _,_ in invalidatePreparedFile() }
        .onChange(of:appUnit) { _,_ in invalidatePreparedFile() }
        .onChange(of:preferences?.units) { _,_ in invalidatePreparedFile() }
        .onChange(of:locale.identifier) { _,_ in invalidatePreparedFile() }
        .onDisappear {
            if !busy,!savingZIP { invalidatePreparedFile() }
        }
        .fileExporter(isPresented: $savingZIP, items: file.map { [$0] } ?? [], contentTypes: [.zip]) { result in
            savingZIP = false
            if case .failure(let failure) = result { error = failure.localizedDescription }
            if pendingInvalidation { pendingInvalidation = false;invalidatePreparedFile() }
        }
    }

    private var presetSection: some View {
        Section("Quick presets") {
            ScrollView(.horizontal) {
                HStack(spacing: DS.Spacing.s) {
                    ForEach(ProjectLayoutExporter.QuickPreset.allCases) { preset in
                        let active = selectedItems == preset.items
                        Button {
                            selectedItems = preset.items
                            invalidatePreparedFile()
                        } label: {
                            Text(LocalizedStringKey(preset.rawValue))
                                .font(.subheadline.weight(active ? .semibold : .medium))
                                .padding(.horizontal, DS.Spacing.m)
                                .padding(.vertical, DS.Spacing.s)
                                .foregroundStyle(active ? DS.ColorToken.brandInk.color : .primary)
                                .background(
                                    DS.ColorToken.brand.color.opacity(active ? 0.22 : 0),
                                    in: RoundedRectangle(cornerRadius: DS.Radius.toolbar, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .liquidGlass(cornerRadius: DS.Radius.toolbar)
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.Radius.toolbar, style: .continuous)
                                .stroke(DS.ColorToken.brand.color.opacity(active ? 1 : 0), lineWidth: DS.Stroke.emphasis)
                        )
                        .disabled(busy || (preset == .photos && photoCount == 0) || (preset != .photos && revision == nil))
                    }
                }
                .padding(.vertical, DS.Spacing.s)
                .padding(.horizontal, DS.Spacing.xs)
            }
            .scrollIndicators(.hidden)
            .listRowInsets(EdgeInsets())
            .listRowBackground(DS.ColorToken.surfaceGrouped.color)
        }
    }

    @ViewBuilder
    private func formatGroupSection(_ group: ProjectLayoutExporter.ExportItem.Group) -> some View {
        let items = ProjectLayoutExporter.ExportItem.allCases.filter { $0.group == group }
        if !items.isEmpty {
            if group == .quick {
                Section {
                    ForEach(items) { item in
                        formatRow(item)
                    }
                }
            } else {
                Section(LocalizedStringKey(group.titleKey)) {
                    ForEach(items) { item in
                        formatRow(item)
                    }
                    if group == .threeD, hasModelSelection, revision != nil {
                        Toggle("Include original source meshes", isOn: $includeSourceMeshes)
                            .onChange(of: includeSourceMeshes) { _, _ in invalidatePreparedFile() }
                    }
                }
            }
        }
    }

    private func formatRow(_ item: ProjectLayoutExporter.ExportItem) -> some View {
        let checked = selectedItems.contains(item)
        let disabled = busy || (item.isFloorContent && revision == nil) || (item == .photos && photoCount == 0)
        return Button {
            if checked { selectedItems.remove(item) } else { selectedItems.insert(item) }
            invalidatePreparedFile()
        } label: {
            HStack(spacing: DS.Spacing.m) {
                Image(systemName: item.systemImage)
                    .frame(width: DS.IconSize.libraryAction.rawValue)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(LocalizedStringKey(item.rawValue))
                        .foregroundStyle(disabled ? .secondary : .primary)
                    itemSubtitle(for: item)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if checked {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    @ViewBuilder
    private func itemSubtitle(for item: ProjectLayoutExporter.ExportItem) -> some View {
        switch item {
        case .ifc:
            Text("OpenBIM IFC files per floor + full building.")
        case .photos:
            if photoCount > 0 {
                Text("\(photoCount) photos in separate floor and room folders.")
            } else {
                Text("No saved photos in this project yet.")
            }
        case .pdf:
            Text("Dimensioned drawings per floor in PDF folder, plus multi-page set.")
        case .png:
            Text("High-resolution (~300 dpi) plan image per floor.")
        case .svg:
            Text("Vector in millimetres with layers per floor: Illustrator, Figma, Inkscape.")
        case .dxf:
            Text("DXF R12 in metres with layers per floor: AutoCAD, LibreCAD, SketchUp.")
        case .usdz:
            Text("3D USDZ model per floor + combined project scene.")
        case .usdc:
            Text("Native USDC models with matching layout JSON.")
        case .obj:
            Text("OBJ 3D mesh named by floor with materials.")
        case .json:
            Text("Structured room, opening and metric layout data.")
        case .reports:
            Text("Saved measurement and verification PDF reports.")
        }
    }

    private func floorsSection(_ revision: ProjectLayoutRevision) -> some View {
        let sorted = revision.floors.sorted { $0.order == $1.order ? $0.name < $1.name : $0.order < $1.order }
        return Section("Floors") {
            if !usingAcceptedRevision {
                Label("Named from each floor scan. Accept a Project Layout to customize floor order.", systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(DS.ColorToken.warning.color)
            }
            HStack {
                Button("Select all") {
                    selectedFloors = Set(sorted.map(\.id))
                    invalidatePreparedFile()
                }
                .disabled(busy || selectedFloors.count == sorted.count)
                Spacer()
                Button("Clear") {
                    selectedFloors.removeAll()
                    invalidatePreparedFile()
                }
                .disabled(busy || selectedFloors.isEmpty)
            }
            .font(.caption)
            ForEach(sorted) { floor in
                Toggle(
                    floor.name,
                    isOn: Binding(
                        get: { selectedFloors.contains(floor.id) },
                        set: { value in
                            if value { selectedFloors.insert(floor.id) } else { selectedFloors.remove(floor.id) }
                            invalidatePreparedFile()
                        }
                    )
                )
            }
            if usingAcceptedRevision {
                NavigationLink("Preview drawing sheets") {
                    ProjectSheetPreview(revision:previewRevision(revision),projectName:projectName,includeSections:includeSectionSheets,sectionCuts:customSectionCuts.filter {selectedFloors.contains($0.key)}.mapValues {[$0]})
                }.disabled(selectedFloors.isEmpty)
            }
        }
    }

    private func previewRevision(_ source:ProjectLayoutRevision) -> ProjectLayoutRevision {
        var value = source;value.floors.removeAll {!selectedFloors.contains($0.id)}
        value.stairLinks?.removeAll {!selectedFloors.contains($0.lowerFloorID) || !selectedFloors.contains($0.upperFloorID)}
        return value
    }

    private func sectionOptions(_ revision:ProjectLayoutRevision) -> some View {
        Section("PDF sections") {
            Toggle("Include observed section sheets",isOn:Binding(get:{includeSectionSheets},set:{includeSectionSheets = $0;invalidatePreparedFile()}))
            if includeSectionSheets {
                Text("Cuts affect drawings only. Saved geometry and measurements are unchanged.").font(.caption).foregroundStyle(.secondary)
                ForEach(revision.floors.filter {selectedFloors.contains($0.id) && $0.envelope != nil}) { floor in
                    NavigationLink {
                        ProjectSectionCutEditor(floor:floor,cut:Binding(get:{customSectionCuts[floor.id]},set:{value in
                            customSectionCuts[floor.id] = value;invalidatePreparedFile()
                        }))
                    } label: {
                        VStack(alignment:.leading) {
                            Text(floor.name)
                            Text(LocalizedStringKey(customSectionCuts[floor.id] == nil ? "Automatic center cuts" : "Custom section cut")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.s) {
            HStack {
                if busy {
                    ProgressView().controlSize(.small)
                    Text("Generating ZIP…").foregroundStyle(.secondary)
                } else if let file {
                    Image(systemName: "doc.zipper").foregroundStyle(.secondary)
                    Text(file.lastPathComponent).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    if let fileSizeBytes {
                        Text(ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Each selected format exports in its own folder inside one ZIP.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .font(.callout)

            if let error {
                Text(error)
                    .foregroundStyle(DS.ColorToken.error.color)
                    .font(.footnote)
            }

            HStack {
                Button("Generate", systemImage: "arrow.down.doc") {
                    Task { await prepare() }
                }
                .dsProminentControl()
                .disabled(!canExport)

                if let file, !busy {
                    ShareLink(item: file) {
                        Label("AirDrop / Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        savingZIP = true
                    } label: {
                        Label("Save", systemImage: "folder")
                    }
                    .buttonStyle(.bordered)
                }
                Spacer()
            }
        }
        .padding()
    }

    private func invalidatePreparedFile() {
        // A save panel may still be copying this URL. Defer retirement until
        // that handoff ends; changes must not delete its source mid-copy.
        if savingZIP { pendingInvalidation = true;return }
        requestID = UUID()
        if !busy, let scratch {
            try? FileManager.default.removeItem(at: scratch)
            self.scratch = nil
        }
        file = nil
        fileSizeBytes = nil
    }

    private func loadProjectState() async {
        error = nil
        do {
            let resolvedIndex = index ?? (try? ProjectIndexStore.read(root: root))
            let resolvedProject = project ?? resolvedIndex?.projects.first(where: { $0.id == projectID })
            loadedIndex = resolvedIndex
            loadedProject = resolvedProject

            if let accepted = try ProjectLayoutStore.read(root: root, projectID: projectID)?.current {
                revision = accepted
                usingAcceptedRevision = true
                selectedFloors = Set(accepted.floors.map(\.id))
            } else if let resolvedProject,
                      let fallback = try? ProjectLayoutExporter.fallbackRevisionFromSavedScans(
                        project: resolvedProject,
                        entries: entries,
                        organization: resolvedIndex?.scanOrganization ?? [:],
                        locale: locale
                      ) {
                revision = fallback
                usingAcceptedRevision = false
                selectedFloors = Set(fallback.floors.map(\.id))
            } else {
                revision = nil
                selectedFloors = []
            }

            let evidence = try? await ProjectEvidenceSummaryCache.shared.summary(
                projectID: projectID,
                entries: entries,
                notesRoot: root,
                summaries: [:]
            )
            photoCount = evidence?.photoCount ?? 0

            if revision == nil, photoCount > 0 {
                selectedItems = [.photos]
            } else if revision == nil, photoCount == 0 {
                error = AppLanguage.text("No floor scans or photos are available to export in this project yet.", locale: locale)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func prepare() async {
        guard canExport else { return }
        invalidatePreparedFile()
        let request = UUID()
        requestID = request
        busy = true
        error = nil
        defer { busy = false }

        var snapshot: ProjectLayoutRevision?
        if needsFloors, var base = revision {
            base.floors.removeAll { !selectedFloors.contains($0.id) }
            base.stairLinks?.removeAll { !selectedFloors.contains($0.lowerFloorID) || !selectedFloors.contains($0.upperFloorID) }
            snapshot = base
        }

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("export-" + UUID().uuidString, isDirectory: true)
        scratch = folder
        let target = folder.appendingPathComponent(ArchivePath.component(projectName) + exportFilenameSuffix)
        let locale = locale
        let unit = ProjectPreferenceResolution.unit(preferences, appDefault: appUnit)
        let preset = ProjectSheetPreset(
            widthPoints: sheetWidth,
            heightPoints: sheetHeight,
            scaleDenominator: sheetScale == 0 ? nil : sheetScale,
            marginPoints: sheetMargin
        )
        let items = selectedItems
        let includeSections = includeSectionSheets
        let sectionCuts = customSectionCuts.filter {selectedFloors.contains($0.key)}.mapValues {[$0]}
        let accepted = usingAcceptedRevision
        let includeCombined = items.count > 1 || items.contains(.pdf) || items.contains(.ifc) || items.contains(.usdz) || items.contains(.usdc) || items.contains(.obj)
        let includeMeshes = hasModelSelection && includeSourceMeshes
        let entries = entries
        let root = root
        let projectID = projectID
        let projectName = projectName
        let photoBundle = items.contains(.photos)
            ? loadedProject.map { ProjectLayoutExporter.PhotoBundle(project: $0, entries: entries, organization: loadedIndex?.scanOrganization ?? [:]) }
            : nil

        do {
            try await BackgroundWork.run {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let reports = items.contains(.reports) ? try SavedProjectReports.snapshot(root: root, projectID: projectID) : []
                let meshes: ProjectSourceMeshes.Snapshot?
                if includeMeshes, let snapshot {
                    meshes = try ProjectSourceMeshes.snapshot(snapshot, entries: entries)
                } else {
                    meshes = nil
                }
                let evidence:ElementMeasurement.Document?
                if snapshot?.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}) == true {
                    evidence = try ElementMeasurementStore.read(root:root,projectID:projectID)
                } else { evidence = nil }
                try ProjectLayoutExporter.writeCustom(
                    snapshot,
                    projectName: projectName,
                    locale: locale,
                    unit: unit,
                    preset: preset,
                    includeSections: includeSections,
                    sectionCuts: sectionCuts,
                    floorFolders: false,
                    groupByFormatFolder: true,
                    items: items,
                    acceptedRevision: accepted,
                    includeCombinedRootUSDAndIFC: includeCombined,
                    savedReports: reports,
                    sourceMeshes: meshes,
                    measurementEvidence:evidence,
                    photoBundle: photoBundle,
                    to: target
                )
            }
            guard !Task.isCancelled, requestID == request else {
                try? FileManager.default.removeItem(at: folder)
                return
            }
            file = target
            let values = try? target.resourceValues(forKeys: [.fileSizeKey])
            fileSizeBytes = values?.fileSize.map(Int64.init)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            if !Task.isCancelled, requestID == request {
                self.error = error.localizedDescription
            }
        }
    }
}


private struct ProjectSectionCutEditor:View {
    let floor:ProjectLayoutRevision.Floor
    @Binding var cut:Segment2D?
    @State private var points:[Point2D] = []
    @Environment(\.dismiss) private var dismiss
    private var selected:Segment2D? {
        guard points.count == 2 else { return nil }
        let value = Segment2D(start:points[0],end:points[1])
        return value.length.isFinite && value.length>0.001 ? value : nil
    }
    var body:some View {
        Form {
            Section {
                Text("Choose two drawing positions for a vertical section. These are not measured points.").font(.caption)
                FeatureSelectionPlan(house:floor.architecturalHouse,selected:$points,maximumSelectionCount:2,allowsDrawingPositions:true).frame(height:350)
                Button("Use floor diagonal") {
                    let b = floor.architecturalHouse.bounds
                    points = [.init(x:b.minX,y:b.minY),.init(x:b.maxX,y:b.maxY)]
                }
                Button("Clear cut points") { points = [] }
            }
            if points.count == 2 {
                Section("Drawing coordinates in metres") {
                    coordinate("Start X",index:0,x:true)
                    coordinate("Start Y",index:0,x:false)
                    coordinate("End X",index:1,x:true)
                    coordinate("End Y",index:1,x:false)
                }
                Button("Use section cut") { if let selected { cut = selected;dismiss() } }.disabled(selected == nil)
            }
            Button("Use automatic center cuts") { cut = nil;dismiss() }
        }.navigationTitle("Section cut")
            .onAppear { if let cut { points = [cut.start,cut.end] } }
    }
    private func coordinate(_ title:String,index:Int,x:Bool) -> some View {
        TextField(LocalizedStringKey(title),value:Binding(get:{
            guard points.indices.contains(index) else { return 0 }
            return x ? points[index].x : points[index].y
        },set:{value in
            guard points.indices.contains(index),value.isFinite else { return }
            if x { points[index].x = value } else { points[index].y = value }
        }),format:.number)
    }
}
