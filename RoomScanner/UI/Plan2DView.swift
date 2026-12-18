import SwiftUI

/// Interactive 2D plan: rendered by `PlanRenderer` in high-resolution bitmap,
/// pinch/scroll zoom, pan drag, double-tap to recenter, 2-point measurement, and photo markers.
struct Plan2DView: View {
    let house: House
    var highlightedWallIDs:Set<UUID> = []
    var highlightedOpeningIDs:Set<UUID> = []
    var resetRequest:Int = 0
    var architecturalFeatures:[ArchitecturalFeature] = []
    var roofWindows:[InclinedOpening] = []
    var avoidRoomLabelCollisions = false
    var evidenceHouse: House? = nil
    var packageURL: URL? = nil
    var layoutRotationRadians: Double = 0
    var northKey: String? = nil
    var dimensionEditingHouse:House? = nil
    var onMeasurementsChanged:(() -> Void)? = nil
    var onEditDimension:((UUID,UUID) -> Void)? = nil
    @State private var editingDimensions = false
    @State private var selectedDimension:PlanDimensionTarget?
    private struct PlanDimensionTarget:Identifiable {
        var roomID:UUID;var elementID:UUID;var point:Point2D;var value:Double
        var id:String { roomID.uuidString+"/"+elementID.uuidString }
    }
    private var dimensionTargets:[PlanDimensionTarget] {
        house.allRooms.flatMap { room in
            room.walls.map { .init(roomID:room.id,elementID:$0.id,point:room.transform.apply($0.segment.midpoint),value:$0.length) } +
            room.openings.map { .init(roomID:room.id,elementID:$0.id,point:room.transform.apply($0.segment.midpoint),value:$0.segment.length) }
        }
    }
    @AppStorage("plan.interiorWallHatch") private var interiorWallHatch = "same"
    @AppStorage("plan.exteriorWallHatch") private var exteriorWallHatch = "same"
    @AppStorage("plan.hatchScale") private var hatchScale = 1.0
    @AppStorage("plan.hatchAngle") private var hatchAngle = 0.0
    @AppStorage("plan.wallHatch") private var wallHatch = PlanRenderer.WallHatch.solid.rawValue
    @AppStorage("planTextScale") private var textScale = 1.0
    @AppStorage("planShowDimensions") private var showDimensions = true
    @AppStorage("planShowLabels") private var showLabels = true
    @AppStorage("planShowObjects") private var showObjects = true
    @AppStorage("planShowGrid") private var showGrid = true
    @AppStorage("measurementDecimalPlaces") private var decimalPlaces = 2
    @AppStorage("measurementUnit") private var appUnit: MeasurementUnit = .both
    @Environment(\.projectPreferences) private var projectPreferences
    @Environment(\.locale) private var locale
    private var unit:MeasurementUnit { ProjectPreferenceResolution.unit(projectPreferences,appDefault:appUnit) }

    @State private var showingOptions = false
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var isMeasuring = false
    @State private var measureStart: CGPoint?
    @State private var measureEnd: CGPoint?
    @State private var lastMeasurementText: String?
    @State private var notes:[ARNote] = []
    @State private var selectedNote:ARNote?
    @AppStorage("evidence.2d.audio") private var showNotes = false
    @AppStorage("evidence.2d.pins") private var showPins = false
    @State private var noteError:String?
    @State private var allPhotos: [ProjectPhotoAsset] = []
    private var photos: [ProjectPhotoAsset] { ProjectPhotoAsset.visible(allPhotos, in: house, fullHouse: evidenceHouse) }
    @AppStorage("evidence.2d.photos") private var showPhotos = false
    @AppStorage("planShowNorthCompass") private var showNorthCompass = true
    @State private var northDegrees: Double = 0
    @State private var showingCompass = false
    @State private var selectedPhoto: ProjectPhotoAsset?

    private var resolvedNorthKey: String { "plan.north." + (northKey ?? house.id.uuidString) }
    private var displayedCompassDegrees: Double {
        let layoutDeg = layoutRotationRadians * 180 / .pi
        return ((northDegrees - layoutDeg).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
    }

    @Environment(\.colorScheme) private var colorScheme
    private var drawingInk:CGColor { CGColor(gray:colorScheme == .dark ? 0.94 : 0.08,alpha:1) }
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                (colorScheme == .dark ? Color(white:0.07) : .white)
                if showGrid { CADGridBackground() }
                if let image = render(size: size) {
                    Image(decorative: image, scale: displayScale * 2)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: size.width, height: size.height)
                        .scaleEffect(scale)
                        .offset(offset)
                }

                // Photo markers on 2D plan
                if showPhotos && !photos.isEmpty {
                    let rot = Transform2D(translation:.zero,rotation:layoutRotationRadians)
                    ForEach(photos) { photo in
                        let pos = viewPoint(from: rot.apply(Point2D(x: photo.photo.viewingPose[12], y: -photo.photo.viewingPose[14])), size: size)
                        if let angle = AnnotationPresentation.planDirection(photo.photo.viewingPose) {
                            photoDirection(at:pos,angle:angle - layoutRotationRadians).stroke(DS.ColorToken.onBrand.color.opacity(0.45),lineWidth:DS.Stroke.separator)
                                .allowsHitTesting(false)
                        }
                        Button { selectedPhoto = photo } label: {
                            EvidenceMarkerGlyph(symbol:AnnotationPresentation.cameraSymbol,number:photo.photo.number,selected:selectedPhoto?.id == photo.id)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(photo.title)
                        .position(pos)
                    }
                }

                if showNotes || showPins {
                    let rot = Transform2D(translation:.zero,rotation:layoutRotationRadians)
                    ForEach(ScanNoteRegistration.visible(notes, in: house).suffix(256).filter { $0.audioFileName == nil ? showPins : showNotes }) { note in
                        if let point = note.viewingPosition {
                            let anchor = viewPoint(from:rot.apply(.init(x:point.x,y:-point.z)),size:size)
                            let label = CGPoint(x:anchor.x,y:anchor.y-(note.anchorPinID == nil ? 0 : 34))
                            if note.anchorPinID != nil { Path { path in path.move(to:anchor); path.addLine(to:label) }.stroke(DS.ColorToken.info.color,lineWidth:DS.Stroke.emphasis).allowsHitTesting(false) }
                            Button { selectedNote = note } label: {
                                EvidenceMarkerGlyph(symbol:note.audioFileName == nil ? "mappin" : AnnotationPresentation.audioSymbol)
                            }.buttonStyle(.plain).accessibilityLabel(note.title ?? AppLanguage.text("Voice note"))
                                .position(label)
                        }
                    }
                }

                // Measurement line overlay
                if editingDimensions {
                    ForEach(dimensionTargets) { target in
                        Button {
                            if let onEditDimension { onEditDimension(target.roomID,target.elementID) }
                            else { selectedDimension = target }
                        } label: {
                            Text(MeasurementFormat.length(target.value,unit:unit,locale:locale)).font(.caption).monospacedDigit()
                        }.buttonStyle(DSCanvasToolStyle())
                            .accessibilityLabel("Edit dimension")
                            .accessibilityValue(MeasurementFormat.length(target.value,unit:unit,locale:locale))
                            .position(viewPoint(from:target.point,size:size))
                    }
                }
                if isMeasuring {
                    Canvas { ctx, _ in
                        if let start = measureStart, let end = measureEnd {
                            var path = Path()
                            path.move(to: start)
                            path.addLine(to: end)
                            ctx.stroke(path, with: .color(DS.ColorToken.onBrand.color), lineWidth: 2)
                            ctx.fill(Path(ellipseIn: CGRect(x: start.x - 4, y: start.y - 4, width: 8, height: 8)), with: .color(DS.ColorToken.onBrand.color))
                            ctx.fill(Path(ellipseIn: CGRect(x: end.x - 4, y: end.y - 4, width: 8, height: 8)), with: .color(DS.ColorToken.onBrand.color))
                        } else if let start = measureStart {
                            ctx.fill(Path(ellipseIn: CGRect(x: start.x - 5, y: start.y - 5, width: 10, height: 10)), with: .color(DS.ColorToken.onBrand.color))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(drag.simultaneously(with: magnify))
            .onTapGesture(count: 2) { withAnimation(.snappy) { resetView() } }
            .simultaneousGesture(
                SpatialTapGesture().onEnded { val in
                    if isMeasuring {
                        let pt = val.location
                        if let start = measureStart {
                            measureEnd = pt
                            let p1 = housePoint(from: start, size: size)
                            let p2 = housePoint(from: pt, size: size)
                            let dist = hypot(p2.x - p1.x, p2.y - p1.y)
                            let text = MeasurementFormat.length(dist, unit: unit, locale: locale)
                            lastMeasurementText = text
                            #if os(macOS)
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(text, forType: .string)
                            #endif
                        } else {
                            measureStart = pt
                            measureEnd = nil
                            lastMeasurementText = nil
                        }
                    }
                }
            )
            .clipped()
        }
        .accessibilityLabel(Text("plan.accessibility"))
        .sheet(item:$selectedDimension) { target in
            if let original = dimensionEditingHouse,let packageURL {
                SavedPlanDimensionEditingView(house:original,packageURL:packageURL,roomID:target.roomID,elementID:target.elementID) {
                    onMeasurementsChanged?()
                }
            }
        }
        .onChange(of:resetRequest) { _,_ in resetView() }
        .onAppear { northDegrees = UserDefaults.standard.object(forKey: resolvedNorthKey) as? Double ?? 0 }
        .onChange(of: resolvedNorthKey) { _, key in northDegrees = UserDefaults.standard.object(forKey: key) as? Double ?? 0 }
        .overlay(alignment:.topTrailing) {
            if showNorthCompass {
                PlanNorthCompassButton(degrees:displayedCompassDegrees) { showingCompass = true }
                    .padding(DS.Spacing.m)
            }
        }
        .popover(isPresented:$showingCompass) {
            NavigationStack {
                Form {
                    Section("North direction") {
                        LabeledContent("North bearing",value:"\(Int(displayedCompassDegrees.rounded()))°")
                        Slider(value:Binding(
                            get:{ northDegrees },
                            set:{ val in
                                northDegrees = ((val.truncatingRemainder(dividingBy:360))+360).truncatingRemainder(dividingBy:360)
                                UserDefaults.standard.set(northDegrees,forKey:resolvedNorthKey)
                            }
                        ),in:0...359,step:1)
                        HStack {
                            ForEach([("N",0.0),("E",90.0),("S",180.0),("W",270.0)],id:\.0) { label,deg in
                                Button(label) {
                                    let target = ((deg + layoutRotationRadians * 180 / .pi).truncatingRemainder(dividingBy:360)+360).truncatingRemainder(dividingBy:360)
                                    northDegrees = target
                                    UserDefaults.standard.set(target,forKey:resolvedNorthKey)
                                }.buttonStyle(.bordered)
                            }
                        }
                        Button("Set top as North") {
                            let target = ((layoutRotationRadians * 180 / .pi).truncatingRemainder(dividingBy:360)+360).truncatingRemainder(dividingBy:360)
                            northDegrees = target
                            UserDefaults.standard.set(target,forKey:resolvedNorthKey)
                        }
                    }
                }.navigationTitle("North direction")
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showingCompass = false } } }
            }.frame(minWidth:280,minHeight:260).presentationDetents([.medium])
        }
        .task(id: packageURL) {
            notes = []; allPhotos = []; selectedNote = nil; selectedPhoto = nil; noteError = nil
            guard let url = packageURL else { return }
            let house = evidenceHouse ?? house, root = ScanVoiceNoteLibrary.root
            do {
                let loaded = try await BackgroundWork.run { try SavedScanEvidence.load(packageURL:url,house:house,notesRoot:root) }
                guard !Task.isCancelled else { return }
                notes = loaded.notes; allPhotos = loaded.photos
                noteError = [loaded.noteFailure,loaded.photoFailure].compactMap { $0 }.joined(separator:"\n")
                if noteError?.isEmpty == true { noteError = nil }
            } catch { if !Task.isCancelled { noteError = error.localizedDescription } }
        }
        .overlay(alignment:.topLeading) { if let noteError { Text(noteError).font(.caption).padding().dsMaterial(in:Capsule()) } }
        .sheet(item:$selectedNote) { note in VoiceNotePlayerSheet(note:note) { saved in
            if let i = notes.firstIndex(where:{ $0.id == saved.id }) { notes[i] = saved.applyingPresentation(from: notes[i]) }
        } }
        .sheet(item: $selectedPhoto) { photo in
            ProjectPhotoGallery(assets: photos, initial: photo.id,compactPresentation:true)
        }
        .safeAreaInset(edge:.bottom) {
            VStack(spacing:8) {
                if let last = lastMeasurementText {
                    HStack {
                        Text("Measured: \(last)").monospacedDigit()
                        Button("Clear") { lastMeasurementText = nil; measureStart = nil; measureEnd = nil }
                    }.font(.caption).padding(8).dsMaterial(in:Capsule())
                }
                ViewThatFits(in:.horizontal) {
                    planTools.fixedSize()
                    ScrollView(.horizontal) { planTools }.scrollIndicators(.hidden)
                }.frame(maxWidth:.infinity)
            }.padding(.horizontal,12).padding(.vertical,8)
        }
        .sheet(isPresented: $showingOptions) {
            NavigationStack {
                Form {
                    Section("Text size") {
                        LabeledContent("Size", value: "\(Int(textScale * 100))%")
                        Slider(value: $textScale, in: 0.7...1.8, step: 0.1) { Text("Text size") }
                    }
                    Section("Wall hatch") {
                        HatchPatternPicker(title:"Wall hatch",selection:$wallHatch)
                            .listRowInsets(EdgeInsets(top:0,leading:DS.Spacing.l,bottom:0,trailing:DS.Spacing.l))
                        HatchPatternPicker(title:"Interior walls",selection:$interiorWallHatch,inherited:wallHatch)
                            .listRowInsets(EdgeInsets(top:0,leading:DS.Spacing.l,bottom:0,trailing:DS.Spacing.l))
                        HatchPatternPicker(title:"Exterior walls",selection:$exteriorWallHatch,inherited:wallHatch)
                            .listRowInsets(EdgeInsets(top:0,leading:DS.Spacing.l,bottom:0,trailing:DS.Spacing.l))
                        if [wallHatch,interiorWallHatch,exteriorWallHatch].contains(where:{ $0 != "same" && $0 != PlanRenderer.WallHatch.solid.rawValue && $0 != PlanRenderer.WallHatch.outline.rawValue }) {
                            LabeledContent("Hatch scale",value:String(format:"%.1f×",hatchScale))
                            Slider(value:$hatchScale,in:0.5...4,step:0.25) { Text("Hatch scale") }
                            LabeledContent("Hatch angle",value:String(Int(hatchAngle))+"°")
                            Slider(value:$hatchAngle,in:0...180,step:15) { Text("Hatch angle") }
                            Button("Reset hatch") { hatchScale = 1; hatchAngle = 0 }
                        }
                    }
                    Section("Visibility") {
                        Toggle("Dimensions", isOn: $showDimensions)
                        Toggle("Room labels", isOn: $showLabels)
                        Toggle("Furniture and objects", isOn: $showObjects)
                        Toggle("Photos", isOn: $showPhotos)
                        Toggle("Voice notes",isOn:$showNotes)
                        Toggle("Pins",isOn:$showPins)
                        Toggle("Drafting grid", isOn: $showGrid)
                        Toggle("North compass", isOn: $showNorthCompass)
                    }
                    Section {
                        Button("Reset view") { resetView(); showingOptions = false }
                        Button("Restore defaults") {
                            textScale = 1; showDimensions = true; showLabels = true
                            showObjects = true; showPhotos = false; showNotes = false; showPins = false; showGrid = true; showNorthCompass = true
                        }
                    }
                }
                .navigationTitle("Plan options")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showingOptions = false } } }
            }
            .presentationDetents([.medium, .large])
            .frame(minWidth: 320, minHeight: 420)
        }
    }

    private var planTools:some View {
        HStack(spacing:8) {
            Button { textScale = max(0.7,((textScale-0.1)*10).rounded()/10) } label: {
                Label("Smaller text",systemImage:"textformat.size.smaller")
            }.disabled(textScale <= 0.7)
            Text("\(Int((textScale*100).rounded()))%").monospacedDigit().font(.caption)
            Button { textScale = min(1.8,((textScale+0.1)*10).rounded()/10) } label: {
                Label("Larger text",systemImage:"textformat.size.larger")
            }.disabled(textScale >= 1.8)
            Button { isMeasuring.toggle();editingDimensions = false } label: { Label("plan.measure",systemImage:DS.Symbol.measure) }
                .buttonStyle(DSCanvasToolStyle(selected:isMeasuring))
            if onEditDimension != nil || (dimensionEditingHouse != nil && packageURL != nil) {
                Button { editingDimensions.toggle();isMeasuring = false } label: { Label("Edit dimensions",systemImage:"pencil.and.ruler") }
                    .buttonStyle(DSCanvasToolStyle(selected:editingDimensions))
            }
            Button { showingOptions = true } label: { Label("Plan options",systemImage:DS.Symbol.options) }
        }.labelStyle(.iconOnly).buttonStyle(DSCanvasToolStyle())
    }

    private func render(size: CGSize) -> CGImage? {
        guard size.width > 10, size.height > 10 else { return nil }
        _ = decimalPlaces // Invalidate the drawing when display precision changes.
        var r = PlanRenderer()
        r.options.highlightedWallIDs = highlightedWallIDs
        r.options.highlightedOpeningIDs = highlightedOpeningIDs
        r.options.architecturalFeatures = architecturalFeatures
        r.options.roofWindows = roofWindows
        r.options.avoidRoomLabelCollisions = avoidRoomLabelCollisions
        r.options.unit = projectPreferences?.units.flatMap(MeasurementUnit.init(rawValue:)) ?? (appUnit == .both ? .meters : appUnit)
        r.options.locale = locale
        r.options.textScale = CGFloat(textScale)
        r.options.transparentBackground = true
        r.options.showFloor = false
        r.options.tintRooms = false
        r.options.showLabelBackground = false
        r.options.showDimensions = showDimensions
        r.options.showOpeningDimensions = showDimensions
        r.options.showRoomLabels = showLabels
        r.options.showObjects = showObjects
        r.options.showObjectLabels = false
        r.options.objectFill = drawingInk.copy(alpha:0.04) ?? drawingInk
        r.options.objectStroke = drawingInk.copy(alpha:0.45) ?? drawingInk
        r.options.wallColor = drawingInk
        r.options.wallHatch = PlanRenderer.WallHatch(rawValue:wallHatch) ?? .solid
        r.options.interiorWallHatch = PlanRenderer.WallHatch(rawValue:interiorWallHatch)
        r.options.exteriorWallHatch = PlanRenderer.WallHatch(rawValue:exteriorWallHatch)
        r.options.hatchScale = hatchScale
        r.options.hatchAngle = hatchAngle
        r.options.dimensionColor = drawingInk
        r.options.dimensionLineColor = drawingInk.copy(alpha:0.55) ?? drawingInk
        r.options.textColor = drawingInk
        // Keep the renderer's distinct glazing colour; wall ink/hatches stop at the opening.
        r.options.mode = .fill
        return r.image(house, pageSize: size, pixelScale: displayScale * 2)
    }

    private func photoDirection(at origin:CGPoint,angle:Double) -> Path {
        let length = Double(AnnotationPresentation.planDirectionLength),half = AnnotationPresentation.planDirectionHalfAngle
        let first = CGPoint(x:origin.x+CGFloat(cos(angle-half)*length),y:origin.y+CGFloat(sin(angle-half)*length))
        let second = CGPoint(x:origin.x+CGFloat(cos(angle+half)*length),y:origin.y+CGFloat(sin(angle+half)*length))
        return Path { path in path.move(to:origin); path.addLine(to:first); path.addLine(to:second); path.closeSubpath() }
    }

    private func housePoint(from viewPt: CGPoint, size: CGSize) -> Point2D {
        let b = house.bounds
        guard !b.isEmpty else { return .zero }
        let inset = size.width * 0.02
        let area = CGRect(x: inset, y: inset, width: size.width - 2 * inset, height: size.height - 2 * inset)
        let margin = showDimensions ? PlanRenderer.dimensionMargin : 0.15
        let ppm = min(Double(area.width) / (b.width + 2 * margin), Double(area.height) / (b.height + 2 * margin))
        let planW = (b.width + 2 * margin) * ppm, planH = (b.height + 2 * margin) * ppm
        let origin = CGPoint(x: area.midX - planW / 2 + margin * ppm - b.minX * ppm,
                             y: area.midY - planH / 2 + margin * ppm - b.minY * ppm)
        let unscaledX = (viewPt.x - size.width / 2 - offset.width) / scale + size.width / 2
        let unscaledY = (viewPt.y - size.height / 2 - offset.height) / scale + size.height / 2
        let cgY = size.height - unscaledY
        let meterX = Double(unscaledX - origin.x) / ppm
        let meterY = Double(cgY - origin.y) / ppm
        return Point2D(x: meterX, y: meterY)
    }

    private func viewPoint(from housePt: Point2D, size: CGSize) -> CGPoint {
        let b = house.bounds
        guard !b.isEmpty else { return .zero }
        let inset = size.width * 0.02
        let area = CGRect(x: inset, y: inset, width: size.width - 2 * inset, height: size.height - 2 * inset)
        let margin = showDimensions ? PlanRenderer.dimensionMargin : 0.15
        let ppm = min(Double(area.width) / (b.width + 2 * margin), Double(area.height) / (b.height + 2 * margin))
        let planW = (b.width + 2 * margin) * ppm, planH = (b.height + 2 * margin) * ppm
        let origin = CGPoint(x: area.midX - planW / 2 + margin * ppm - b.minX * ppm,
                             y: area.midY - planH / 2 + margin * ppm - b.minY * ppm)
        let unscaledX = origin.x + CGFloat(housePt.x * ppm)
        let cgY = origin.y + CGFloat(housePt.y * ppm)
        let unscaledY = size.height - cgY
        let viewX = (unscaledX - size.width / 2) * scale + size.width / 2 + offset.width
        let viewY = (unscaledY - size.height / 2) * scale + size.height / 2 + offset.height
        return CGPoint(x: viewX, y: viewY)
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { v in offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height) }
            .onEnded { _ in lastOffset = offset }
    }

    private func resetView() {
        scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero
        measureStart = nil; measureEnd = nil; lastMeasurementText = nil
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { v in scale = min(max(lastScale * v.magnification, 0.5), 8) }
            .onEnded { _ in lastScale = scale }
    }
}

/// Quiet paper drafting grid; optional, independent of actual measurement geometry.
private struct CADGridBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colorScheme == .dark ? Color(white:0.07) : .white))
            let minor: CGFloat = 16
            let major: CGFloat = minor * 5
            for x in stride(from: 0, through: size.width, by: minor) {
                var line = Path(); line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(line, with: .color((colorScheme == .dark ? Color.white : .black).opacity(x.truncatingRemainder(dividingBy: major) == 0 ? 0.08 : 0.025)), lineWidth: DS.Stroke.separator)
            }
            for y in stride(from: 0, through: size.height, by: minor) {
                var line = Path(); line.move(to: CGPoint(x: 0, y: y)); line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color((colorScheme == .dark ? Color.white : .black).opacity(y.truncatingRemainder(dividingBy: major) == 0 ? 0.08 : 0.025)), lineWidth: DS.Stroke.separator)
            }
        }
        .ignoresSafeArea()
    }
}

/// Visual pattern choice; names remain available to VoiceOver without crowding the row.
private struct HatchPatternPicker:View {
    let title:LocalizedStringKey
    @Binding var selection:String
    var inherited:String? = nil
    @State private var presented = false
    @ScaledMetric(relativeTo:.body) private var swatchHeight = 18
    var body:some View {
        Button { presented = true } label: {
            HStack {
                Text(title).foregroundStyle(.primary); Spacer()
                HatchSwatch(pattern:selection == "same" ? inherited ?? "Solid" : selection)
                    .frame(width:54,height:swatchHeight)
                    .frame(minHeight:DS.Size.minimumTouchTarget).contentShape(Rectangle())
                    .highPriorityGesture(DragGesture(minimumDistance:12).onEnded { value in
                        guard abs(value.translation.height) > abs(value.translation.width) else { return }
                        step(value.translation.height < 0 ? 1 : -1)
                    })
                Image(systemName:"chevron.up.chevron.down").font(.caption)
            }
        }
        .accessibilityValue(Text(LocalizedStringKey(selection == "same" ? "Same as main pattern" : selection)))
        .accessibilityAdjustableAction { direction in
            switch direction { case .increment:step(1); case .decrement:step(-1); @unknown default:break }
        }
        .sheet(isPresented:$presented) {
            NavigationStack {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:100))],spacing:DS.Spacing.m) {
                        if let inherited { choice("same",pattern:inherited) }
                        ForEach(PlanRenderer.WallHatch.allCases,id:\.rawValue) { choice($0.rawValue,pattern:$0.rawValue) }
                    }.padding()
                }.navigationTitle(title)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { presented = false } } }
            }.presentationDetents([.medium,.large])
        }
    }
    private func step(_ offset:Int) {
        let patterns = (inherited == nil ? [] : ["same"])+PlanRenderer.WallHatch.allCases.map(\.rawValue)
        let index = patterns.firstIndex(of:selection) ?? 0
        selection = patterns[(index+offset+patterns.count)%patterns.count]
    }
    private func choice(_ value:String,pattern:String) -> some View {
        Button { selection = value; presented = false } label: {
            HatchSwatch(pattern:pattern).frame(height:70)
                .overlay(alignment:.topTrailing) {
                    if selection == value { Image(systemName:"checkmark.circle.fill").padding(DS.Spacing.xs) }
                    else if value == "same" { Image(systemName:"arrow.turn.down.right").padding(DS.Spacing.xs) }
                }
        }.buttonStyle(.plain)
            .accessibilityLabel(Text(LocalizedStringKey(value == "same" ? "Same as main pattern" : value)))
            .accessibilityAddTraits(selection == value ? .isSelected : [])
    }
}
private struct HatchSwatch:View {
    let pattern:String
    var body:some View {
        Canvas { context,size in
            let rect = CGRect(origin:.zero,size:size)
            context.stroke(Path(rect),with:.color(.primary),lineWidth:0.65)
            guard let style = PlanRenderer.WallHatch(rawValue:pattern) else { return }
            if style == .solid { context.fill(Path(rect),with:.color(.primary)); return }
            if style == .outline { return }
            let gap:CGFloat = 10
            if style == .stipple {
                for x in stride(from:gap/2,to:size.width,by:gap) {
                    for y in stride(from:gap/2,to:size.height,by:gap) {
                        context.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2,height:2)),with:.color(.primary))
                    }
                }; return
            }
            var path = Path()
            if [.horizontal,.vertical,.grid,.brick].contains(style) {
                if style != .vertical {
                    for y in stride(from:gap,to:size.height,by:gap) { path.move(to:CGPoint(x:0,y:y)); path.addLine(to:CGPoint(x:size.width,y:y)) }
                }
                if style == .vertical || style == .grid {
                    for x in stride(from:gap,to:size.width,by:gap) { path.move(to:CGPoint(x:x,y:0)); path.addLine(to:CGPoint(x:x,y:size.height)) }
                }
                if style == .brick {
                    for row in 0...Int(size.height/gap) {
                        for x in stride(from:row.isMultiple(of:2) ? gap : 2*gap,to:size.width,by:2*gap) {
                            path.move(to:CGPoint(x:x,y:CGFloat(row)*gap)); path.addLine(to:CGPoint(x:x,y:min(size.height,CGFloat(row+1)*gap)))
                        }
                    }
                }
            } else {
                for x in stride(from:-size.height,to:size.width,by:gap) {
                    path.move(to:CGPoint(x:x,y:0)); path.addLine(to:CGPoint(x:x+size.height,y:size.height))
                    if style == .doubleDiagonal { path.move(to:CGPoint(x:x+3,y:0)); path.addLine(to:CGPoint(x:x+3+size.height,y:size.height)) }
                    if style == .cross { path.move(to:CGPoint(x:x+size.height,y:0)); path.addLine(to:CGPoint(x:x,y:size.height)) }
                }
            }
            context.stroke(path,with:.color(.primary),style:StrokeStyle(lineWidth:0.65,dash:style == .dashed ? [5,4] : []))
        }.clipped().foregroundStyle(.primary)
            .background(DS.ColorToken.card.color)
            .accessibilityHidden(true)
    }
}

private struct PlanNorthCompassButton:View {
    let degrees:Double
    let action:()->Void
    var body:some View {
        Button(action:action) {
            VStack(spacing:1) {
                Text("N").font(.caption2.bold()).foregroundStyle(DS.ColorToken.error.color)
                Image(systemName:"location.north.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DS.ColorToken.accent.color)
                    .rotationEffect(.degrees(degrees))
            }
            .frame(width:DS.Size.minimumTouchTarget,height:DS.Size.minimumTouchTarget)
            .dsMaterial(in:Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("North direction")
        .accessibilityValue("\(Int(degrees.rounded()))°")
    }
}
