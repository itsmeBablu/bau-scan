#if os(iOS)
import SwiftUI
import ARKit
import SceneKit
import AVFoundation

/// Owns its ARSession only after explicit Start. No RoomPlan session access.
struct TapMeasurementView:View {
    let floor:ProjectLayoutRevision.Floor
    let context:ElementCheckReviewView.Context
    @State private var draft = TapMeasurementDraft()
    @State private var started = false
    @State private var cameraActive = false
    @State private var busy = false
    @State private var saved = false
    @State private var document:ElementMeasurement.Document?
    @State private var quantity = ElementMeasurement.Quantity.wallLength
    @State private var alignSaved = false
    @State private var roomID:UUID?
    @State private var elementID:UUID?
    @State private var selectedAnchor:Int?
    @State private var matchedIDs:[Int] = []
    @State private var alignmentHits:[ElementMeasurement.Hit] = []
    @State private var snapshot:ElementReview.Snapshot?
    @State private var preview:TapMeasurementAlignment.Preview?
    @State private var reviewedAssociation = false
    @State private var pendingObservation:ElementMeasurement.Observation?
    @State private var message = "Move slowly to detect surfaces, then tap the two ends of the same dimension."
    @State private var worker:Task<Void,Never>?
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    @AppStorage("measurementUnit") private var unit:MeasurementUnit = .both
    private var room:FloorPlan? { floor.observationHouse.allRooms.first {$0.id == roomID} }
    private var anchors:[TapMeasurementAlignment.Anchor] { room.map(TapMeasurementAlignment.anchors) ?? [] }
    private var collectingAlignment:Bool { alignSaved && draft.association == nil && draft.repeats.isEmpty }
    private var associationCurrent:Bool {
        guard let association = draft.association else { return true }
        return association.snapshot.floorID == floor.id && floor.observationHouse.allRooms.first(where:{$0.id == association.snapshot.room.id}) == association.snapshot.room && association.sources == floor.sources
    }
    private var targetReady:Bool {
        guard let room else { return false }
        if quantity == .clearCeilingHeight { return true }
        return quantity == .wallLength ? room.walls.contains {$0.id == elementID} : room.openings.contains {$0.id == elementID}
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                Text(AppLanguage.text(draft.association == nil ? "Unaligned tap measurement" : "Aligned measurement evidence",locale:locale)).font(.headline)
                Text("Recording evidence does not change geometry or replace a locked value. Physical accuracy remains unknown.").font(.caption)
                if !started {
                    Picker("Quantity",selection:$quantity) {
                        ForEach(ElementMeasurement.Quantity.allCases,id:\.self) { Text(AppLanguage.text(MeasurementEvidenceLabels.quantity($0),locale:locale)).tag($0) }
                    }
                    Toggle("Associate with a saved room",isOn:$alignSaved)
                    if alignSaved { targetSetup }
                }
                if cameraActive {
                    TapMeasurementCamera(points:collectingAlignment ? alignmentHits.map(\.position) : draft.repeats.flatMap { $0.hits.map(\.position) }+(draft.first.map { [$0.position] } ?? []),onHit:receive,onInvalidated:stop)
                        .frame(height:320).clipShape(RoundedRectangle(cornerRadius:DS.Radius.floating))
                    if !collectingAlignment { Button("Clear selected endpoint") { draft.clearPoint() } }
                } else if !started {
                    Button("Start separate measurement session") { worker = Task { await start() } }.disabled(busy || document == nil || (alignSaved && (!targetReady || anchors.count < 3)))
                }
                if collectingAlignment && started { alignmentControls }
                if let association = draft.association {
                    Text(association.snapshot.room.name).font(.headline)
                    SavedMeasurementCornerMap(room:association.snapshot.room,anchors:TapMeasurementAlignment.anchors(association.snapshot.room),selected:selectedAnchor,matched:matchedIDs,target:elementID,measured:draft.repeats.flatMap { $0.hits.compactMap { draft.session.pose?.apply($0.position) } },select:{_ in})
                    Text("Review the measured line against the selected saved element. Alignment residual is not measurement accuracy.").font(.caption)
                    Toggle("I reviewed this saved-target association",isOn:$reviewedAssociation).disabled(draft.repeats.isEmpty || !associationCurrent)
                    Button("Remove saved-target association") { removeAssociation() }.disabled(saved || busy)
                }
                Text(AppLanguage.text(message,locale:locale)).font(.caption)
                ForEach(Array(draft.repeats.enumerated()),id:\.offset) { index,value in
                    Text(String(index+1)+" · "+MeasurementFormat.length(value.metres,unit:unit,locale:locale))
                }
                Text("Measure the same dimension for every repeat. Up to 20 readings are retained; their median is saved, not an accuracy estimate.").font(.caption)
                Button(AppLanguage.text(draft.association == nil ? "Save unaligned measurement evidence" : "Save reviewed measurement evidence",locale:locale)) { worker = Task { await save() } }
                    .disabled(draft.repeats.isEmpty || busy || saved || document == nil || (draft.association != nil && (!reviewedAssociation || !associationCurrent)))
                if started && !cameraActive && !saved {
                    Text("The camera is stopped. Completed readings can still be saved. Reopen this screen to start a new session.").font(.caption)
                }
                Button("Reload measurement evidence") { worker = Task { await load() } }.disabled(busy || saved)
                if busy { ProgressView() }
            }.padding()
        }.navigationTitle("Tap measurement")
            .task { await load() }
            .onChange(of:quantity) { _,_ in elementID = nil }
            .onChange(of:roomID) { _,_ in elementID = nil }
            .onChange(of:floor) { _,_ in stop();reviewedAssociation = false;message = "The saved layout changed. Remove the target association to retain readings as unbound evidence." }
            .onChange(of:phase) { _,value in if value != .active { stop() } }
            .onDisappear { stop();worker?.cancel();worker = nil }
    }
    private var targetSetup:some View {
        Group {
            Text("Choose the saved element, then match at least three identifiable saved corners before measuring.").font(.caption)
            Picker("Saved room",selection:$roomID) {
                Text("Choose room").tag(Optional<UUID>.none)
                ForEach(floor.observationHouse.allRooms) { Text($0.name).tag(Optional($0.id)) }
            }
            if let room {
                if quantity != .clearCeilingHeight {
                    Picker("Measured target",selection:$elementID) {
                        Text("Choose element").tag(Optional<UUID>.none)
                        if quantity == .wallLength {
                            ForEach(room.walls) { wall in Text(String(wall.id.uuidString.prefix(8))+" · "+MeasurementFormat.length(wall.length,unit:unit,locale:locale)).tag(Optional(wall.id)) }
                        } else { ForEach(room.openings) { Text(String($0.id.uuidString.prefix(8))).tag(Optional($0.id)) } }
                    }
                } else { Text("For clear height, tap directly aligned floor and ceiling points. Wall height is not a substitute.").font(.caption) }
                SavedMeasurementCornerMap(room:room,anchors:anchors,selected:selectedAnchor,matched:[],target:elementID,measured:[],select:{ selectedAnchor = $0 })
                if anchors.count < 3 { Text("This room lacks enough supported saved corners. Use unaligned measurement evidence instead.").font(.caption) }
            }
        }
    }
    private var alignmentControls:some View {
        Group {
            if let room {
                SavedMeasurementCornerMap(room:room,anchors:anchors,selected:selectedAnchor,matched:matchedIDs,target:elementID,measured:[],select:{ id in if preview == nil && !matchedIDs.contains(id) { selectedAnchor = id } })
            }
            Picker("Saved corner to match",selection:$selectedAnchor) {
                Text("Choose corner").tag(Optional<Int>.none)
                ForEach(anchors.filter {!matchedIDs.contains($0.id)}) { anchor in Text(String(anchor.id+1)+" · "+AppLanguage.text(anchor.labelKey,locale:locale)).tag(Optional(anchor.id)) }
            }.disabled(!cameraActive || preview != nil)
            Text("Select a numbered saved corner, then tap the same physical corner in the camera view.").font(.caption)
            Text("Saved corners are scan estimates. Match only corners you can identify physically; skip rounded or ambiguous features.").font(.caption)
            Text(AppLanguage.text("Matched corners",locale:locale)+": "+String(matchedIDs.count)+" · "+AppLanguage.text("At least 3 required",locale:locale)).font(.caption).monospacedDigit()
            Button("Preview corner alignment") { buildPreview() }.disabled(!cameraActive || matchedIDs.count < 3)
            if let preview,let residual = preview.session.maximumResidual {
                Text(AppLanguage.text("Fit residual",locale:locale)+": "+MeasurementFormat.length(residual,unit:unit,locale:locale)).font(.caption)
                Text("A small residual does not verify physical accuracy. Confirm that every corner corresponds to the saved plan.").font(.caption)
                Button("Confirm corner alignment") {
                    do { try draft.bind(preview,elementID:elementID,quantity:quantity,sources:floor.sources);self.preview = nil;message = "Alignment confirmed. Now tap the two ends of the selected dimension." }
                    catch { message = "Alignment or saved target changed. Clear the matches and review again." }
                }.disabled(!cameraActive || !draft.active)
            }
            Button("Clear corner matches") { matchedIDs = [];alignmentHits = [];preview = nil;selectedAnchor = nil }.disabled(!cameraActive)
            Button("Continue without room alignment") { removeAssociation() }.disabled(!cameraActive)
        }
    }
    private func receive(_ hit:ElementMeasurement.Hit) {
        if collectingAlignment {
            guard preview == nil,let selectedAnchor,!matchedIDs.contains(selectedAnchor),matchedIDs.count < 12 else { return }
            alignmentHits.append(hit);matchedIDs.append(selectedAnchor);self.selectedAnchor = nil
            message = "Corner retained. Select another saved corner before the next tap."
        } else {
            do { try draft.add(hit);reviewedAssociation = false;pendingObservation = nil;message = draft.first == nil ? "Reading retained. Tap the first endpoint for another repeat." : "First endpoint selected. Tap the second endpoint." }
            catch { message = "No valid reading. Use two distinct points on detected surfaces." }
        }
    }
    private func buildPreview() {
        guard cameraActive,draft.active,let snapshot else { return }
        do { preview = try TapMeasurementAlignment.preview(session:draft.session,snapshot:snapshot,anchorIDs:matchedIDs,hits:alignmentHits) }
        catch { preview = nil;message = "Corner matches are inconsistent, inverted or insufficiently spread. Review them; no alignment was applied." }
    }
    private func removeAssociation() {
        draft.clearAssociation();alignSaved = false;preview = nil;selectedAnchor = nil;matchedIDs = [];alignmentHits = [];pendingObservation = nil;reviewedAssociation = false
        message = "Association removed. Raw readings are retained as unbound evidence."
    }
    @MainActor private func load() async {
        guard !busy else { return };busy = true;defer { busy = false }
        do {
            let loaded = try await BackgroundWork.run { try ElementMeasurementStore.read(root:context.root,projectID:context.projectID) }
            guard !Task.isCancelled else { return };document = loaded
            if roomID == nil { roomID = floor.observationHouse.allRooms.first?.id }
            if let pendingObservation,loaded.observations.contains(pendingObservation) { saved = true;message = "Measurement evidence saved. The layout is unchanged." }
        } catch { if !Task.isCancelled { document = nil;message = "Measurement evidence could not be loaded. Existing data was retained." } }
    }
    private func stop() {
        cameraActive = false;draft.invalidate();preview = nil
        if started && !saved { message = "Tracking interrupted or camera stopped. The incomplete endpoint pair was discarded." }
    }
    @MainActor private func start() async {
        guard !started,!busy,phase == .active,ARWorldTrackingConfiguration.isSupported,let document else { return }
        guard document.sessions.count < 100,document.observations.count < 2000 else { message = "Measurement evidence limit reached. Existing evidence was retained.";return }
        let baseline = floor
        busy = true;defer { busy = false }
        let allowed = await AVCaptureDevice.requestAccess(for:.video)
        guard !Task.isCancelled,phase == .active,floor == baseline else { return }
        guard allowed else { message = "Camera permission is required for tap measurements.";return }
        if alignSaved {
            guard let room,targetReady,anchors.count >= 3 else { return }
            let existing = document.snapshots.first {$0.floorID == floor.id && $0.room == room}
            guard existing != nil || document.snapshots.count < 100 else { message = "Measurement evidence limit reached. Existing evidence was retained.";return }
            snapshot = existing ?? .init(id:UUID(),floorID:floor.id,room:room)
            selectedAnchor = nil;matchedIDs = [];alignmentHits = [];preview = nil
            message = "Select a numbered saved corner, then tap the same physical corner in the camera view."
        }
        draft = TapMeasurementDraft();started = true;cameraActive = true
    }
    @MainActor private func save() async {
        guard !busy,!saved,let document,associationCurrent,draft.association == nil || reviewedAssociation else { return }
        busy = true;defer { busy = false };cameraActive = false;draft.invalidate()
        do {
            let observation = try pendingObservation ?? draft.observation(quantity:quantity),session = draft.session
            pendingObservation = observation
            let snapshots = draft.association.map { [$0.snapshot] } ?? []
            if let existing = document.observations.first(where:{$0.id == observation.id}) {
                guard existing == observation,document.sessions.contains(session) else { throw ElementMeasurement.Failure.stale }
                saved = true;message = "Measurement evidence saved. The layout is unchanged.";return
            }
            let updated = try await BackgroundWork.run {
                try ElementMeasurementStore.append(root:context.root,projectID:context.projectID,expectedRevision:document.revision,floor:floor,snapshots:snapshots,sessions:[session],observations:[observation])
            }
            guard !Task.isCancelled else { return }
            self.document = updated;saved = true;message = "Measurement evidence saved. The layout is unchanged."
        } catch { message = "Evidence could not be saved. Readings are retained here. Reload measurement evidence before retrying." }
    }
}

private struct SavedMeasurementCornerMap:View {
    let room:FloorPlan
    let anchors:[TapMeasurementAlignment.Anchor]
    let selected:Int?
    let matched:[Int]
    let target:UUID?
    let measured:[TechnicalPoint3]
    var select:(Int)->Void
    private var polygon:[Point2D] { room.floorPolygon.map(room.transform.apply) }
    private let projection = EnvelopeCornerProjection(yaw:Double.pi/8,pitch:Double.pi/4)
    private var projectedBounds:Rect2D {
        Rect2D.bounding(polygon.map { projection.project(.init(x:$0.x,y:0,z:-$0.y)) }+anchors.map { projection.project($0.position) })
    }
    private func location(_ p:TechnicalPoint3,in size:CGSize,bounds:Rect2D) -> CGPoint {
        let b = bounds,q = projection.project(p),scale = min((Double(size.width)-48)/max(b.width,0.01),(Double(size.height)-48)/max(b.height,0.01))
        return .init(x:Double(size.width)/2+(q.x-b.center.x)*scale,y:Double(size.height)/2-(q.y-b.center.y)*scale)
    }
    private func location(_ p:Point2D,in size:CGSize,bounds:Rect2D) -> CGPoint { location(.init(x:p.x,y:0,z:-p.y),in:size,bounds:bounds) }
    var body:some View {
        GeometryReader { geometry in
            let plotBounds = projectedBounds
            Canvas { context,size in
                guard let first = polygon.first else { return }
                var boundary = Path();boundary.move(to:location(first,in:size,bounds:plotBounds))
                for point in polygon.dropFirst() { boundary.addLine(to:location(point,in:size,bounds:plotBounds)) };boundary.closeSubpath()
                context.stroke(boundary,with:.color(.secondary),lineWidth:1.5)
                if let segment = room.walls.first(where:{$0.id == target})?.segment ?? room.openings.first(where:{$0.id == target})?.segment {
                    var line = Path();line.move(to:location(room.transform.apply(segment.start),in:size,bounds:plotBounds));line.addLine(to:location(room.transform.apply(segment.end),in:size,bounds:plotBounds))
                    context.stroke(line,with:.color(DS.ColorToken.brand.color),lineWidth:4)
                }
                if measured.count >= 2 {
                    for i in stride(from:0,to:measured.count-1,by:2) {
                        var line = Path();line.move(to:location(measured[i],in:size,bounds:plotBounds));line.addLine(to:location(measured[i+1],in:size,bounds:plotBounds))
                        context.stroke(line,with:.color(.cyan),style:.init(lineWidth:2,dash:[4,3]))
                    }
                }
                for anchor in anchors {
                    let point = location(anchor.position,in:size,bounds:plotBounds)
                    let rect = CGRect(x:point.x-10,y:point.y-10,width:20,height:20)
                    context.fill(Path(ellipseIn:rect),with:.color(anchor.id == selected ? DS.ColorToken.brand.color : matched.contains(anchor.id) ? .green : .white))
                    context.stroke(Path(ellipseIn:rect),with:.color(.gray),lineWidth:1)
                    context.draw(Text(String(anchor.id+1)).font(DS.Typography.planMarker).foregroundColor(DS.ColorToken.onBrand.color),at:point)
                }
            }.contentShape(Rectangle()).clipped().onTapGesture { point in
                if let anchor = anchors.min(by:{a,b in
                    let p = location(a.position,in:geometry.size,bounds:plotBounds),q = location(b.position,in:geometry.size,bounds:plotBounds)
                    return hypot(p.x-point.x,p.y-point.y) < hypot(q.x-point.x,q.y-point.y)
                }) {
                    let p = location(anchor.position,in:geometry.size,bounds:plotBounds)
                    if hypot(p.x-point.x,p.y-point.y) <= 24 { select(anchor.id) }
                }
            }
        }.frame(height:210).background(DS.ColorToken.surfaceGrouped.color,in:RoundedRectangle(cornerRadius:DS.Radius.panel))
            .accessibilityLabel("Saved room corner map")
    }
}

private struct TapMeasurementCamera:UIViewRepresentable {
    var points:[TechnicalPoint3]
    var onHit:(ElementMeasurement.Hit)->Void
    var onInvalidated:()->Void
    func makeCoordinator() -> Coordinator { Coordinator(onHit:onHit,onInvalidated:onInvalidated) }
    func makeUIView(context:Context) -> ARSCNView {
        let view = ARSCNView(frame:.zero)
        view.session = ARSession();view.session.delegate = context.coordinator
        view.session.delegateQueue = .main
        context.coordinator.view = view
        view.addGestureRecognizer(UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.tap(_:))))
        let config = ARWorldTrackingConfiguration();config.worldAlignment = .gravity;config.planeDetection = [.horizontal,.vertical]
        view.session.run(config)
        return view
    }
    func updateUIView(_ uiView:ARSCNView,context:Context) {
        context.coordinator.onHit = onHit;context.coordinator.onInvalidated = onInvalidated
        context.coordinator.show(points)
    }
    static func dismantleUIView(_ uiView:ARSCNView,coordinator:Coordinator) {
        coordinator.stopped = true;uiView.session.pause();uiView.session.delegate = nil;coordinator.view = nil
    }
    final class Coordinator:NSObject,ARSessionDelegate {
        weak var view:ARSCNView?
        var onHit:(ElementMeasurement.Hit)->Void
        var onInvalidated:()->Void
        var stopped = false
        var hadStableTracking = false
        var lastTimestamp:TimeInterval?
        var frameID = UUID()
        private var shownPoints:[TechnicalPoint3] = []
        private let marks = SCNNode()
        func show(_ points:[TechnicalPoint3]) {
            guard points != shownPoints,let view else { return };shownPoints = points
            if marks.parent == nil { view.scene.rootNode.addChildNode(marks) }
            marks.childNodes.forEach { $0.removeFromParentNode() }
            let vertices = points.map { SCNVector3(Float($0.x),Float($0.y),Float($0.z)) }
            for vertex in vertices {
                let sphere = SCNSphere(radius:0.012);sphere.firstMaterial?.diffuse.contents = UIColor.systemOrange;sphere.firstMaterial?.lightingModel = .constant
                let node = SCNNode(geometry:sphere);node.position = vertex;marks.addChildNode(node)
            }
            if vertices.count >= 2 {
                let indices:[Int32] = (0..<(vertices.count/2*2)).map(Int32.init)
                let geometry = SCNGeometry(sources:[SCNGeometrySource(vertices:vertices)],elements:[SCNGeometryElement(indices:indices,primitiveType:.line)])
                geometry.firstMaterial?.diffuse.contents = UIColor.systemOrange;geometry.firstMaterial?.lightingModel = .constant
                marks.addChildNode(SCNNode(geometry:geometry))
            }
        }
        init(onHit:@escaping(ElementMeasurement.Hit)->Void,onInvalidated:@escaping()->Void) { self.onHit = onHit;self.onInvalidated = onInvalidated }
        @objc func tap(_ gesture:UITapGestureRecognizer) {
            guard !stopped,let view,let frame = view.session.currentFrame,frame.camera.trackingState == .normal else { return }
            let age = ProcessInfo.processInfo.systemUptime-frame.timestamp
            guard (0...0.5).contains(age),let query = view.raycastQuery(from:gesture.location(in:view),allowing:.existingPlaneGeometry,alignment:.any),
                  let result = view.session.raycast(query).first else { return }
            let p = result.worldTransform.columns.3,c = frame.camera.transform.columns.3
            guard (0.1...8).contains(simd_distance(SIMD3(p.x,p.y,p.z),SIMD3(c.x,c.y,c.z))) else { return }
            if lastTimestamp != frame.timestamp { lastTimestamp = frame.timestamp;frameID = UUID() }
            let hit = ElementMeasurement.Hit(position:.init(x:Double(p.x),y:Double(p.y),z:Double(p.z)),normal:nil,method:.plane,frameID:frameID,frameTime:frame.timestamp,ageSeconds:age,trackingStable:true)
            guard (try? hit.validate()) != nil else { return }
            onHit(hit)
        }
        private func invalidate() {
            guard !stopped else { return };stopped = true;view?.session.pause();onInvalidated()
        }
        func session(_ session:ARSession,cameraDidChangeTrackingState camera:ARCamera) {
            if camera.trackingState == .normal { hadStableTracking = true }
            else if hadStableTracking { invalidate() }
        }
        func sessionWasInterrupted(_ session:ARSession) { invalidate() }
        func session(_ session:ARSession,didFailWithError error:Error) { invalidate() }
    }
}
#endif
