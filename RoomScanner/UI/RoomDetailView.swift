import SwiftUI

/// Room detail view: 2D Plan / 3D Viewer / Measurements tabs, export (⌘E),
/// titre renommable.
struct RoomDetailView: View {
    @Environment(RoomStore.self) private var store
    let record: RoomRecord
    var displayName: String? = nil
    @State private var plan: FloorPlan?
    @State private var loadError: String?
    @State private var actionError: String?
    /// `-RoomScannerInitialTab viewer|measures` et `-RoomScannerInitialViewerMode 2d|ar` au lancement (captures, essais).
    @State private var tab: Tab = {
        switch UserDefaults.standard.string(forKey: "RoomScannerInitialTab") { case "viewer": .viewer; case "measures": .measures; default: .plan }
    }()
    @State private var renaming = false
    @State private var renamedTitle: String?
    @State private var exporting = false
    @State private var showingStudio = false
    @State private var showingVoiceNotes = false
    @State private var newName = ""
    @State private var viewerState: ViewerState = {
        let s = ViewerState()
        switch UserDefaults.standard.string(forKey: "RoomScannerInitialViewerMode") { case "2d": s.mode = .twoD; case "ar": s.mode = .ar; default: break }
        s.showDimensions = UserDefaults.standard.bool(forKey: "RoomScannerInitialDimensions")
        return s
    }()

    typealias Tab = ScanDetailTab

    private var currentRecord: RoomRecord { store.records.first { $0.id == record.id } ?? record }
    private var effectiveTitle: String { renamedTitle ?? displayName ?? currentRecord.name }
    private func namedExportSubject(for plan: FloorPlan) -> ExportSubject {
        var namedPlan = plan
        namedPlan.name = effectiveTitle
        var subject = ExportSubject(record: currentRecord, plan: namedPlan, packageURL: store.packageURL(for: currentRecord))
        subject.name = effectiveTitle
        return subject
    }

    var body: some View {
        Group {
            if let plan {
                content(plan)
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
            ScanDetailToolbar(ready:plan != nil,export:{ exporting = true },
                              design:{ viewerState.mode = .threeD; showingStudio = true },
                              rename:{ newName = effectiveTitle; renaming = true })
        }
        .sheet(isPresented: $showingVoiceNotes) {
            ScanVoiceNotesSheet(reference: .init(kind: .room,itemID: record.id,library: store.isCloud ? "icloud" : "local"),location: store.location)
        }
        .sheet(isPresented: $exporting) {
            if let plan { ExportSheet(subject: namedExportSubject(for: plan)).environment(store) }
        }
        .studioPresentation(isPresented: $showingStudio) {
            if let plan {
                let scan = try? RoomPackage.readScan(from: store.packageURL(for: currentRecord))
                NavigationStack { StudioProjectView(seed: .seed(house: House(room: plan),source: .room,id: currentRecord.id,scans: scan.map { [$0] } ?? []),storageRoot: store.location.documentsURL) }
            }
        }
        .alert("detail.rename", isPresented: $renaming) {
            TextField("detail.rename.placeholder", text: $newName)
            Button("common.ok") { rename() }
            Button("common.cancel", role: .cancel) {}
        }
        .task(id: record.id) { load() }
        .alert("Error",isPresented:Binding(get:{ actionError != nil },set:{ if !$0 { actionError = nil } })) {
            Button("OK") { actionError = nil }
        } message: { Text(actionError ?? "") }
    }

    @ViewBuilder private func content(_ plan: FloorPlan) -> some View {
        VStack(spacing: 0) {
            ScanDetailTabPicker(selection:$tab)
            .padding(.horizontal)
            .padding(.vertical, 8)
            switch tab {
            case .plan:
                let aligned = RoomFeatureAlignment.rotatedPreview(House(room: plan), radians: UserDefaults.standard.double(forKey: "plan.align." + plan.id.uuidString))
                #if os(macOS)
                Plan2DView(house: aligned, packageURL: store.packageURL(for: currentRecord), layoutRotationRadians: UserDefaults.standard.double(forKey: "plan.align." + plan.id.uuidString), northKey: plan.id.uuidString,dimensionEditingHouse:House(id:plan.id,name:plan.name,stories:[Story(index:plan.story,rooms:[plan])]),onMeasurementsChanged:load)
                    .onDrag { DragExportProvider.provider(subject: namedExportSubject(for: plan), format: .pdf) }
                    .help("mac.dragHint")
                #else
                Plan2DView(house: aligned, packageURL: store.packageURL(for: currentRecord), layoutRotationRadians: UserDefaults.standard.double(forKey: "plan.align." + plan.id.uuidString), northKey: plan.id.uuidString,dimensionEditingHouse:House(id:plan.id,name:plan.name,stories:[Story(index:plan.story,rooms:[plan])]),onMeasurementsChanged:load)
                #endif
            case .viewer:
                VStack(spacing: 0) {
                    ViewerView(house: House(room: plan), state: viewerState,photoPackageURL:store.packageURL(for:currentRecord))
                    ViewerControls(state: viewerState, usdzURL: RoomPackage.usdzURL(in: store.packageURL(for: currentRecord)),onVoiceNote: { showingVoiceNotes = true })
                }
            case .measures: MeasuresView(plan: plan, reveals: store.latestRevealSummary?.captureID == currentRecord.id ? store.latestRevealSummary : nil, onRename: { newName = currentRecord.name; renaming = true })
            case .photos:
                HousePhotosTabView(house: House(room: plan), packageURL: store.packageURL(for: currentRecord))
            }
        }
        #if os(macOS)
        .background {
            Group {
                ScanDetailKeyboardShortcuts(selection:$tab)
                Button("") { viewerState.resetToken += 1 }.keyboardShortcut("0", modifiers: .command)
            }
            .opacity(0)
            .allowsHitTesting(false)
        }
        #endif
    }

    private func load() {
        do {
            let original = try store.plan(for:currentRecord)
            let subject = try ExportSubject(record:currentRecord,plan:original,packageURL:store.packageURL(for:currentRecord)).resolvingAcceptedLayout()
            guard subject.house.allRooms.count == 1,let accepted = subject.house.allRooms.first,accepted.id == original.id else { throw ProjectLayoutStore.Failure.invalid }
            plan = accepted
        } catch { loadError = error.localizedDescription }
    }

    private func rename() {
        do {
            try store.rename(.room(currentRecord), to: newName)
            let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { renamedTitle = trimmed }
            load()
        } catch {
            actionError = error.localizedDescription
        }
    }
}

/// Structured list of measurements (area, perimeter, height, walls, openings, objects).
struct MeasuresView: View {
    let plan: FloorPlan
    var reveals: OpeningRevealReview.Summary? = nil
    var onRename: (() -> Void)? = nil
    @AppStorage("measurementUnit") private var appUnit: MeasurementUnit = .both
    @Environment(\.projectPreferences) private var projectPreferences
    @Environment(\.locale) private var locale
    private var unit:MeasurementUnit { ProjectPreferenceResolution.unit(projectPreferences,appDefault:appUnit) }
    private var m: RoomMeasurements { RoomMeasurements(plan: plan) }

    var body: some View {
        List {
            Section("measures.summary") {
                Text("Walls show length × height. Doors and windows show width × height. Verify critical dimensions with a laser or tape.").font(.footnote).foregroundStyle(.secondary)
                if let onRename { Button(action: onRename) { LabeledContent("Room name",value: plan.name) } }
                row("measures.area", MeasurementFormat.squareMeters(m.floorArea,locale:locale))
                row("measures.perimeter", MeasurementFormat.length(m.perimeter, unit:unit,locale:locale))
                row("measures.ceiling", ceilingText)
            }
            Section("measures.walls") {
                ForEach(Array(m.walls.enumerated()), id: \.element.id) { i, w in
                    WallMeasurementValueRow(index:i+1,wall:w,unit:unit,patch:reveals?.patch(for:w.id,in:plan))
                }
            }
            if !m.openings.isEmpty {
                Section("measures.openings") {
                    ForEach(m.openings) { OpeningMeasurementValueRow(opening: $0, room: plan, unit: unit, reveal: reveals?.value(for: $0.id, in: plan)) }
                }
            }
            if !m.objects.isEmpty {
                Section("measures.objects") {
                    ForEach(m.objects) { o in
                        row(ObjectNaming.localizedName(o.category),
                            "\(MeasurementFormat.length(o.width, unit:unit,locale:locale)) × \(MeasurementFormat.length(o.depth, unit:unit,locale:locale)) × \(MeasurementFormat.length(o.height, unit:unit,locale:locale))", o.confidence)
                    }
                }
            }
        }
    }

    private var ceilingText: String {
        let r = m.ceilingHeight
        return abs(r.upperBound - r.lowerBound) < 0.02
            ? MeasurementFormat.length(r.lowerBound, unit:unit,locale:locale)
            : "\(MeasurementFormat.length(r.lowerBound, unit:unit,locale:locale)) – \(MeasurementFormat.length(r.upperBound, unit:unit,locale:locale))"
    }

    private func row(_ title: LocalizedStringKey, _ value: String, _ confidence: Confidence? = nil) -> some View { row(Text(title), value, confidence) }
    private func row(_ title: String, _ value: String, _ confidence: Confidence? = nil) -> some View { row(Text(title), value, confidence) }
    private func row(_ title: Text, _ value: String, _ confidence: Confidence?) -> some View {
        #if os(macOS)
        DSMacMeasurementRow(title: title, value: value, confidence: confidence)
        #else
        HStack {
            title
            Spacer()
            Text(value).foregroundStyle(.secondary).monospacedDigit()
            if let confidence, confidence != .high {
                Image(systemName: confidence == .medium ? "questionmark.circle" : "exclamationmark.circle")
                    .foregroundStyle(confidence == .medium ? .orange : .red)
                    .accessibilityLabel(Text(confidence == .medium ? "confidence.medium" : "confidence.low"))
            }
        }
        #endif
    }
}


struct RevealMeasurementRow: View {
    let result: OpeningRevealReview.Result
    let unit: MeasurementUnit
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text("Estimated wall thickness at this opening").font(.caption)
            Text(MeasurementFormat.length(result.metres, unit: unit, locale: locale)).monospacedDigit()
            HStack {
                Text("Repeat spread")
                Text(MeasurementFormat.length(result.spread, unit: unit == .meters ? .millimeters : unit, locale: locale))
                    .monospacedDigit()
            }.font(.caption2).foregroundStyle(.secondary)
            Text("Both faces and jambs · temporary estimate · verify on site")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

struct OpeningMeasurementValueRow: View {
    let opening: RoomMeasurements.OpeningMeasure
    let room: FloorPlan
    let unit: MeasurementUnit
    var reveal: OpeningRevealReview.Result? = nil
    @Environment(\.locale) private var locale

    var body: some View {
        let host = room.openings.first(where: { $0.id == opening.id })?.wallID
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack {
                Text(openingName(opening.kind))
                if let index = room.walls.firstIndex(where: { $0.id == host }) {
                    Text("measures.wall \(index + 1)").foregroundStyle(.secondary)
                }
                if opening.confidence != .high || host == nil {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(DS.ColorToken.warning.color)
                        .accessibilityLabel(Text("Check opening dimensions"))
                }
            }
            Text(openingText(opening)).monospacedDigit().foregroundStyle(.secondary)
            if let reveal { RevealMeasurementRow(result: reveal, unit: unit) }
        }
    }

    private func openingName(_ kind: Opening.Kind) -> String {
        switch kind {
        case .door: AppLanguage.text("opening.door",locale:locale)
        case .window: AppLanguage.text("opening.window",locale:locale)
        case .opening: AppLanguage.text("opening.opening",locale:locale)
        }
    }

    private func openingText(_ o: RoomMeasurements.OpeningMeasure) -> String {
        var t = "\(MeasurementFormat.length(o.width, unit:unit,locale:locale)) × \(MeasurementFormat.length(o.height, unit:unit,locale:locale))"
        if o.kind == .window { t += " · " + String(localized:"measures.sill \(MeasurementFormat.length(o.sillHeight, unit:unit,locale:locale))",locale:locale) }
        return t
    }

}

struct WallPatchValueRow: View {
    let result: WallPatchReview.Result
    let unit: MeasurementUnit
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment:.leading,spacing:DS.Spacing.xs) {
            Text("Local finished thickness · temporary").font(.caption)
            Text(MeasurementFormat.length(result.metres,unit:unit,locale:locale)).monospacedDigit()
            HStack {
                Text("From nearest wall end")
                Text(MeasurementFormat.length(result.distanceFromNearEnd,unit:unit,locale:locale)).monospacedDigit()
            }.font(.caption2).foregroundStyle(.secondary)
            HStack {
                Text("Repeat spread")
                Text(MeasurementFormat.length(result.spread,unit:unit == .meters ? .millimeters : unit,locale:locale))
                    .monospacedDigit()
            }.font(.caption2).foregroundStyle(.secondary)
        }
    }
}

struct WallMeasurementValueRow:View {
    let index:Int
    let wall:RoomMeasurements.WallMeasure
    let unit:MeasurementUnit
    var reviewThickness: Double? = nil
    var patch: WallPatchReview.Result? = nil
    @Environment(\.locale) private var locale
    var body:some View {
        VStack(alignment:.leading,spacing:DS.Spacing.xs) {
            HStack {
                Text("measures.wall \(index)")
                Spacer()
                Text(MeasurementFormat.length(wall.length,unit:unit,locale:locale)+" × "+MeasurementFormat.length(wall.height,unit:unit,locale:locale)).monospacedDigit().foregroundStyle(.secondary)
                if wall.confidence != .high {
                    Image(systemName:wall.confidence == .medium ? "questionmark.circle" : "exclamationmark.circle")
                        .foregroundStyle(DS.ColorToken.warning.color)
                        .accessibilityLabel(Text(wall.confidence == .medium ? "confidence.medium" : "confidence.low"))
                }
            }
            if let patch, wall.thickness == nil {
                WallPatchValueRow(result:patch,unit:unit)
            }
            if patch == nil || wall.thickness != nil || reviewThickness != nil {
                HStack(alignment:.top) {
                    Text("Wall thickness")
                    Spacer()
                    if let thickness = wall.thickness ?? reviewThickness { Text(MeasurementFormat.length(thickness,unit:unit,locale:locale)).monospacedDigit() }
                    else { Text("Not established from this scan") }
                }.font(.caption).foregroundStyle(.secondary)
            }
            if wall.thickness != nil || reviewThickness != nil || patch != nil {
                Text(wall.thicknessSource == .manuallyVerified ? "Entered thickness · accuracy not certified" : "Scan-derived thickness estimate · accuracy not certified").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}
