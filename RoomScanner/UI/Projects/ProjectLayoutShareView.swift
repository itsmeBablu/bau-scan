import SwiftUI

struct ProjectLayoutShareView:View {
    let projectID:UUID
    let projectName:String
    let root:URL
    @State private var exportSelection = ProjectLayoutExporter.Selection.everything
    @State private var revision:ProjectLayoutRevision?
    @State private var selected = Set<UUID>()
    @State private var file:URL?
    @State private var error:String?
    @State private var busy = false
    @State private var scratch:URL?
    @Environment(\.locale) private var locale
    @AppStorage("project.sheet.width") private var sheetWidth = 842.0
    @AppStorage("project.sheet.height") private var sheetHeight = 595.0
    @AppStorage("project.sheet.scale") private var sheetScale = 0.0
    @AppStorage("project.sheet.margin") private var sheetMargin = 30.0
    @Environment(\.projectPreferences) private var preferences
    @AppStorage("measurementUnit") private var appUnit:MeasurementUnit = .meters
    var body:some View {
        Form {
            if let revision {
                Section("Export format") {
                    Picker("Include",selection:$exportSelection) { ForEach(ProjectLayoutExporter.Selection.allCases) { choice in Text(choice.rawValue).tag(choice) } }
                        .disabled(busy)
                        .onChange(of:exportSelection) { _,_ in file = nil }
                }
                Section("Floors to export") {
                    ForEach(revision.floors.sorted { $0.order < $1.order }) { floor in
                        Toggle(floor.name,isOn:Binding(get:{ selected.contains(floor.id) },set:{ value in
                            if value { selected.insert(floor.id) } else { selected.remove(floor.id) };file = nil
                        })).disabled(busy)
                    }
                }
                Section {
                    NavigationLink("Preview drawing sheets") { ProjectSheetPreview(revision:revision,projectName:projectName) }
                    Button("Prepare all selected floors · ZIP") { Task { await prepare() } }.disabled(busy || selected.isEmpty)
                    if busy { ProgressView() }
                    if let file { ShareLink(item:file) { Label("AirDrop / Share layouts",systemImage:"square.and.arrow.up") } }
                    Text("Each floor folder includes PDF, report, DXF, OBJ, IFC, USDZ and structured JSON from the same accepted revision. DWG is unavailable on this device. Models use metres and Y-up coordinates.").font(.caption)
                }
            }
            if let error { Text(error).font(.caption) }
        }.navigationTitle("Export Project Layouts")
            .task {
                do {
                    revision = try ProjectLayoutStore.read(root:root,projectID:projectID)?.current
                    selected = Set(revision?.floors.map(\.id) ?? [])
                    if revision == nil { error = "Accept a project layout before exporting." }
                } catch { self.error = error.localizedDescription }
            }
            .onDisappear { if !busy,let scratch { try? FileManager.default.removeItem(at:scratch) } }
    }
    private func prepare() async {
        guard var snapshot = revision else { return }
        snapshot.floors.removeAll { !selected.contains($0.id) }
        snapshot.stairLinks?.removeAll { !selected.contains($0.lowerFloorID) || !selected.contains($0.upperFloorID) }
        busy = true;error = nil;file = nil
        defer { busy = false }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        scratch = folder
        do {
            let target = folder.appendingPathComponent(ArchivePath.component(projectName)+"-Layouts.zip")
            let locale = locale
            let unit = ProjectPreferenceResolution.unit(preferences,appDefault:appUnit)
            let preset = ProjectSheetPreset(widthPoints:sheetWidth,heightPoints:sheetHeight,scaleDenominator:sheetScale == 0 ? nil : sheetScale,marginPoints:sheetMargin)
            let exportSelection = exportSelection
            try await BackgroundWork.run {
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                let reports = exportSelection.report ? try SavedProjectReports.snapshot(root:root,projectID:projectID) : []
                try ProjectLayoutExporter.write(snapshot,projectName:projectName,locale:locale,unit:unit,preset:preset,floorFolders:true,selection:exportSelection,savedReports:reports,to:target)
            }
            guard !Task.isCancelled else { try? FileManager.default.removeItem(at:folder);return };file = target
        } catch { try? FileManager.default.removeItem(at:folder);self.error = error.localizedDescription }
    }
}
