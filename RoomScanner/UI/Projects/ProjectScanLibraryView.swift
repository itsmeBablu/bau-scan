import SwiftUI

struct ProjectScanLibraryView: View {
    let projectID: UUID
    let technical: Bool
    var onScan:(()->Void)? = nil
    @Environment(RenovationWorkspace.self) private var workspace
    @Environment(\.locale) private var locale
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var textSize
    private var columns: [GridItem] {
        if !technical,UIDevice.current.userInterfaceIdiom == .phone,!textSize.isAccessibilitySize {
            return [GridItem(.flexible(minimum:0),spacing:12),GridItem(.flexible(minimum:0),spacing:12)]
        }
        return DS.libraryColumns(compact:sizeClass == .compact,textSize:textSize)
    }
    #else
    private var columns: [GridItem] { [GridItem(.adaptive(minimum: DS.Size.libraryCardMinimumWidth))] }
    #endif
    @AppStorage private var layout:String
    init(projectID:UUID,technical:Bool,onScan:(()->Void)? = nil) {
        self.projectID = projectID; self.technical = technical; self.onScan = onScan
        _layout = AppStorage(wrappedValue:"grid",technical ? "ui.technicalLibrary.layout" : "ui.houseLibrary.layout")
    }
    @State private var closedBuildings: Set<ProjectScanGrouping.BuildingKey> = []
    @State private var closedLevels: Set<LevelIdentity> = []
    private struct LevelIdentity: Hashable {
        let building: ProjectScanGrouping.BuildingKey
        let level: ProjectScanGrouping.LevelKey
    }
    private var entries: [ProjectLibraryEntry] {
        workspace.project(projectID)?.references.compactMap(workspace.entry).filter {
            technical ? $0.reference.kind == .technicalRoom : ($0.reference.kind == .house || $0.reference.kind == .room)
        } ?? []
    }
    private var buildings: [ProjectScanGrouping.Building] {
        ProjectScanGrouping.buildings(entries:entries,organization:workspace.index.scanOrganization ?? [:],locale:locale)
    }
    var body: some View {
        Group {
            if entries.isEmpty { ContentUnavailableView("No scans yet",systemImage:technical ? "wrench.and.screwdriver" : "house") }
            else if layout != "list" {
                ScrollView { LazyVStack(alignment:.leading,spacing:DS.Spacing.l) { groups }.padding(DS.Spacing.l) }
            } else {
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:DS.Spacing.l) { groups }
                        .padding(DS.Spacing.l)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement:.primaryAction) {
                Menu {
                    if let onScan {
                        Button(action:onScan) { Label(AppLanguage.text(technical ? "Scan Technik room" : "Scan a house"),systemImage:"viewfinder") }
                        Divider()
                    }
                    Picker("Layout",selection:$layout) {
                        Label("List",systemImage:"list.bullet").tag("list")
                        Label("Grid",systemImage:"square.grid.2x2").tag("grid")
                        Label("Full width",systemImage:"rectangle").tag("fullWidth")
                    }.pickerStyle(.inline)
                } label: {
                    Image(systemName:"ellipsis").dsIcon(.libraryAction,weight:.light)
                        .frame(width:DS.Size.libraryAction,height:DS.Size.libraryAction)
                }.accessibilityLabel("View options").accessibilityIdentifier("scan.library.options")
            }
        }
        .safeAreaInset(edge:.bottom) {
            if let onScan {
                HStack {
                    Spacer()
                    Button(action:onScan) {
                        Image(systemName:"plus").dsIcon(.libraryAction,weight:.light)
                            .frame(width:DS.Size.libraryAction,height:DS.Size.libraryAction)
                    }.accessibilityLabel(AppLanguage.text(technical ? "Scan Technik room" : "Scan a house"))
                        .buttonStyle(.plain).dsMaterial(in:Circle())
                }.padding(.horizontal).padding(.bottom,8)
            }
        }
    }

    private var groups: some View {
        ForEach(buildings) { building in
            VStack(alignment:.leading,spacing:DS.Spacing.m) {
                if let name = building.id.name {
                    Button {
                        if closedBuildings.contains(building.id) { closedBuildings.remove(building.id) }
                        else { closedBuildings.insert(building.id) }
                    } label: {
                        HStack {
                            Label(name,systemImage:"building.2").font(.headline)
                            Spacer()
                            Image(systemName:closedBuildings.contains(building.id) ? "chevron.right" : "chevron.down").font(.caption)
                        }.foregroundStyle(.primary).frame(minHeight:44)
                    }.buttonStyle(.plain)
                }
                if building.id.name == nil || !closedBuildings.contains(building.id) {
                    if layout != "list" {
                        LazyVGrid(columns:layout == "fullWidth" ? [GridItem(.flexible())] : columns,spacing:DS.Spacing.l) {
                            ForEach(displayLevels(building).flatMap(\.scans)) { entry in
                                VStack(alignment:.leading,spacing:6) {
                                    if let level = building.levels.first(where:{ $0.scans.contains { $0.id == entry.id } }) {
                                        Text(levelName(level.id)).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                    }
                                    scanCell(entry)
                                }.frame(maxWidth:.infinity,alignment:.leading)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    } else {
                    ForEach(displayLevels(building)) { level in
                        let identity = LevelIdentity(building:building.id,level:level.id)
                        VStack(alignment:.leading,spacing:DS.Spacing.s) {
                            Button {
                                if closedLevels.contains(identity) { closedLevels.remove(identity) }
                                else { closedLevels.insert(identity) }
                            } label: {
                                HStack {
                                    Text(levelName(level.id)).font(.subheadline.weight(.medium))
                                    Spacer()
                                    Text(String(level.scans.count)).font(.caption).foregroundStyle(.secondary)
                                    Image(systemName:closedLevels.contains(identity) ? "chevron.right" : "chevron.down").font(.caption)
                                }.foregroundStyle(.primary).frame(minHeight:44)
                            }.buttonStyle(.plain)
                            if !closedLevels.contains(identity) { scanRows(level.scans) }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                    }
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    @ViewBuilder private func scanRows(_ scans:[ProjectLibraryEntry]) -> some View {
        if layout == "grid" {
            LazyVGrid(columns: columns, spacing: DS.Spacing.l) {
                ForEach(scans) { scanCell($0) }
            }.frame(maxWidth:.infinity,alignment:.leading)
        } else {
            ForEach(scans) { entry in
                scanCell(entry)
                if layout == "list" { Divider().padding(.vertical,DS.Spacing.s) }
            }
        }
    }
    private func scanCell(_ entry:ProjectLibraryEntry) -> some View {
        VStack(alignment:.leading,spacing:DS.Spacing.s) {
            ProjectEntryRow(entry:entry,card:layout != "list",layoutPreview:true,previewHeight:layout == "fullWidth" ? 240 : 170).dsLibraryButton()
            if entry.reference.kind == .house || entry.reference.kind == .room,let summary = workspace.scanSummaries[entry.id] {
                DisclosureGroup("Rooms") {
                    ForEach(summary.roomDetails) { room in
                        HStack(alignment:.top) {
                            VStack(alignment:.leading) {
                                Text(room.displayName(locale:locale))
                                let mapped = workspace.organization(for:entry.reference)?.storyLevels?[room.story] ?? workspace.organization(for:entry.reference)?.level
                                Text(mapped.map { workspace.floorName($0,projectID:projectID,locale:locale) } ?? AppLanguage.text("Unassigned level",locale:locale))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(room.area > 0 && room.area.isFinite ? MeasurementFormat.squareMeters(room.area,locale:locale) : AppLanguage.text("Area unavailable",locale:locale)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.font(.caption).foregroundStyle(.secondary)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func displayLevels(_ building:ProjectScanGrouping.Building) -> [ProjectScanGrouping.Level] {
        building.levels.sorted { a,b in
            switch (a.id.number,b.id.number) {
            case let (x?,y?): return x > y
            case (_?,nil): return true
            case (nil,_?): return false
            default: return levelName(a.id).localizedStandardCompare(levelName(b.id)) == .orderedAscending
            }
        }
    }
    private func levelName(_ key:ProjectScanGrouping.LevelKey) -> String {
        if let level = key.number { return workspace.floorName(level,projectID:projectID,locale:locale) }
        return key.otherName ?? AppLanguage.text("Unassigned level",locale:locale)
    }
}
