import SwiftUI
import CoreGraphics

struct ProjectSheetPreview:View {
    let revision:ProjectLayoutRevision
    let projectName:String
    var includeSections = true
    var sectionCuts:[UUID:[Segment2D]] = [:]
    @AppStorage("project.sheet.width") private var width = 842.0
    @AppStorage("project.sheet.height") private var height = 595.0
    @AppStorage("project.sheet.scale") private var scale = 0.0
    @AppStorage("project.sheet.margin") private var margin = 30.0
    @Environment(\.locale) private var locale
    @Environment(\.projectPreferences) private var preferences
    @AppStorage("measurementUnit") private var appUnit:MeasurementUnit = .meters
    @State private var image:CGImage?
    @State private var selected = 0
    @State private var page = 0
    @State private var pageCount = 0
    @State private var loading = false
    @State private var refresh = UUID()
    @State private var error:String?
    private var floors:[ProjectLayoutRevision.Floor] { revision.floors.sorted { $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order } }
    private var preset:ProjectSheetPreset { .init(widthPoints:width,heightPoints:height,scaleDenominator:scale == 0 ? nil : scale,marginPoints:margin) }
    private var requestKey:String {
        let cuts = sectionCuts.keys.sorted {$0.uuidString<$1.uuidString}.map {id in
            id.uuidString+(sectionCuts[id] ?? []).map {"\($0.start.x),\($0.start.y),\($0.end.x),\($0.end.y)"}.joined(separator:";")
        }.joined(separator:"|")
        let unit = ProjectPreferenceResolution.unit(preferences,appDefault:appUnit)
        return "\(projectName)|\(width)|\(height)|\(scale)|\(margin)|\(selected)|\(page)|\(includeSections)|\(cuts)|\(locale.identifier)|\(unit.rawValue)|\(refresh)"
    }
    var body:some View {
        Form {
            Section("Sheet preset") {
                Picker("Paper",selection:$width) { Text("A4 landscape").tag(842.0);Text("A3 landscape").tag(1191.0) }
                    .onChange(of:width) { _,value in height = value == 1191 ? 842 : 595 }
                Picker("Scale",selection:$scale) { Text("Fit standard scale").tag(0.0);Text("1:20").tag(20.0);Text("1:50").tag(50.0);Text("1:100").tag(100.0);Text("1:200").tag(200.0) }
                Stepper("Margins: \(Int(margin)) pt",value:$margin,in:12...90,step:6)
            }
            Section("Floor") {
                Picker("Sheet",selection:$selected) { ForEach(Array(floors.enumerated()),id:\.offset) { i,floor in Text(floor.name).tag(i) } }
                if floors.indices.contains(selected),preset.clips(floors[selected].architecturalHouse) { Text("Selected scale clips this floor. Choose a smaller scale or larger paper.").foregroundStyle(DS.ColorToken.error.color) }
                if pageCount>1 {
                    Picker("Drawing page",selection:$page) {
                        ForEach(0..<pageCount,id:\.self) { index in Text("Page \(index+1)").tag(index) }
                    }
                }
                if loading { ProgressView() }
                if let image { Image(decorative:image,scale:1).resizable().scaledToFit() }
                if let error { Text(error).font(.caption) }
            }
        }.navigationTitle("Drawing sheet preview")
            .onChange(of:selected) { _,_ in page = 0;pageCount = 0 }
            .onChange(of:revision) { _,_ in selected = 0;page = 0;pageCount = 0;refresh = UUID() }
            .task(id:requestKey) { await preview() }
    }
    private func preview() async {
        let token = requestKey
        image = nil;error = nil;loading = true
        defer { if requestKey == token { loading = false } }
        guard floors.indices.contains(selected),preset.valid else { pageCount = 0;return }
        let floor = floors[selected],preset = preset,pageIndex = page,includeSections = includeSections,sectionCuts = sectionCuts
        do {
            let revision = revision,projectName = projectName,locale = locale
            let unit = ProjectPreferenceResolution.unit(preferences,appDefault:appUnit)
            let result = try await BackgroundWork.run {
                try ProjectDrawingSet.previewPage(revision,floorID:floor.id,projectName:projectName,preset:preset,locale:locale,unit:unit,pageIndex:pageIndex,includeSections:includeSections,sectionCuts:sectionCuts)
            }
            let decoded = try await PhotoThumbnailCache.shared.image(data:result.png,maximumPixelSize:1200)
            guard !Task.isCancelled,requestKey == token else { return };pageCount = result.pageCount;page = result.pageIndex;image = decoded;error = nil
        } catch { if !Task.isCancelled,requestKey == token { image = nil;self.error = error.localizedDescription;pageCount = 0 } }
    }
}
