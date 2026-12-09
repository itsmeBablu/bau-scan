import SwiftUI
import CoreGraphics

struct ProjectSheetPreview:View {
    let revision:ProjectLayoutRevision
    let projectName:String
    @AppStorage("project.sheet.width") private var width = 842.0
    @AppStorage("project.sheet.height") private var height = 595.0
    @AppStorage("project.sheet.scale") private var scale = 0.0
    @AppStorage("project.sheet.margin") private var margin = 30.0
    @Environment(\.locale) private var locale
    @Environment(\.projectPreferences) private var preferences
    @AppStorage("measurementUnit") private var appUnit:MeasurementUnit = .meters
    @State private var image:CGImage?
    @State private var selected = 0
    @State private var error:String?
    private var floors:[ProjectLayoutRevision.Floor] { revision.floors.sorted { $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order } }
    private var preset:ProjectSheetPreset { .init(widthPoints:width,heightPoints:height,scaleDenominator:scale == 0 ? nil : scale,marginPoints:margin) }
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
                if let image { Image(decorative:image,scale:1).resizable().scaledToFit() }
                if let error { Text(error).font(.caption) }
            }
        }.navigationTitle("Drawing sheet preview")
            .task(id:"\(width)|\(height)|\(scale)|\(margin)|\(selected)") { await preview() }
    }
    private func preview() async {
        guard floors.indices.contains(selected),preset.valid else { return }
        let floor = floors[selected],preset = preset
        do {
            let revision = revision,projectName = projectName,locale = locale
            let unit = ProjectPreferenceResolution.unit(preferences,appDefault:appUnit)
            let result = try await BackgroundWork.run {
                try ProjectDrawingSet.previewPNG(revision,floorID:floor.id,projectName:projectName,preset:preset,locale:locale,unit:unit)
            }
            let decoded = try await PhotoThumbnailCache.shared.image(data:result,maximumPixelSize:1200)
            guard !Task.isCancelled else { return };image = decoded;error = nil
        } catch { if !Task.isCancelled { image = nil;self.error = error.localizedDescription } }
    }
}
