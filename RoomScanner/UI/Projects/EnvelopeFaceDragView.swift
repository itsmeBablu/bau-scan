import SwiftUI

/// Dragging edits the numeric draft in its face plane or along a world axis in
/// 3D. Shared-corner/host checks still control whether Apply is available.
struct EnvelopeFaceDragView:View {
    let face:ArchitecturalEnvelope.Face
    @Binding var vertices:[TechnicalPoint3]
    @State private var spatialEditing = false
    @State private var dragStarts:[Int:CGPoint] = [:]
    var body:some View {
        Picker("Corner editing view",selection:$spatialEditing) {
            Text("Face plane").tag(false)
            Text("3D axes").tag(true)
        }.pickerStyle(.segmented)
        if spatialEditing {
            EnvelopeSpatialCornerView(face:face,vertices:$vertices)
        } else if let projection = EnvelopeFaceProjection(face) {
            GeometryReader { geometry in
                let bounds = Rect2D.bounding(face.vertices.map(projection.project)).insetBy(0.3)
                let scale = min(max(1,geometry.size.width-2*DS.Spacing.xl)/max(0.1,bounds.width),max(1,geometry.size.height-2*DS.Spacing.xl)/max(0.1,bounds.height))
                let offset = CGPoint(x:(geometry.size.width-bounds.width*scale)/2,y:(geometry.size.height-bounds.height*scale)/2)
                let map:(TechnicalPoint3)->CGPoint = { point in
                    let p = projection.project(point)
                    return .init(x:offset.x+(p.x-bounds.minX)*scale,y:geometry.size.height-offset.y-(p.y-bounds.minY)*scale)
                }
                ZStack {
                    DS.ColorToken.surfaceGrouped.color
                    Canvas { context,_ in
                        guard let first = vertices.first else { return }
                        var path = Path();path.move(to:map(first))
                        for point in vertices.dropFirst() { path.addLine(to:map(point)) }
                        path.closeSubpath()
                        context.stroke(path,with:.color(DS.ColorToken.textPrimary.color),lineWidth:DS.Stroke.emphasis)
                    }
                    ForEach(vertices.indices,id:\.self) { i in
                        Text("\(i+1)").font(.caption.bold()).foregroundStyle(DS.ColorToken.onAccent.color)
                            .frame(width:DS.IconSize.medium.rawValue,height:DS.IconSize.medium.rawValue)
                            .background(DS.ColorToken.accent.color,in:Circle())
                            .position(map(vertices[i]))
                            .accessibilityLabel("Corner \(i+1)")
                            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("face-draft")).onChanged { value in
                                if dragStarts[i] == nil { dragStarts[i] = map(vertices[i]) }
                                guard let start = dragStarts[i] else { return }
                                let location = CGPoint(x:start.x+value.translation.width,y:start.y+value.translation.height)
                                let point = Point2D(x:(location.x-offset.x)/scale+bounds.minX,y:(geometry.size.height-location.y-offset.y)/scale+bounds.minY)
                                if let world = projection.unproject(point),vertices.indices.contains(i) { vertices[i] = world }
                            }.onEnded { _ in dragStarts.removeValue(forKey:i) })
                    }
                }.coordinateSpace(name:"face-draft")
            }.frame(height:320)
        }
    }
}


private struct EnvelopeSpatialCornerView:View {
    let face:ArchitecturalEnvelope.Face
    @Binding var vertices:[TechnicalPoint3]
    @State private var axis = EnvelopeCornerProjection.Axis.y
    @State private var yaw = -Double.pi/4
    @State private var pitch = Double.pi/6
    @State private var starts:[Int:TechnicalPoint3] = [:]
    private var projection:EnvelopeCornerProjection { .init(yaw:yaw,pitch:pitch) }
    var body:some View {
        VStack {
            Picker("Move along axis",selection:$axis) {
                ForEach(EnvelopeCornerProjection.Axis.allCases,id:\.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).disabled(!starts.isEmpty)
            HStack {
                Button("Rotate view") { yaw = (yaw + .pi/4).truncatingRemainder(dividingBy:2 * .pi) }
                Spacer()
                Button("Tilt view") { pitch = pitch < .pi/4 ? .pi/3 : .pi/6 }
            }.disabled(!starts.isEmpty)
        }
        Text("Drag a numbered corner along the selected world axis. Rotate the view if that axis points toward you. Changes stay in the draft until Apply.").font(.caption).foregroundStyle(.secondary)
        GeometryReader { geometry in
            let bounds = Rect2D.bounding(face.vertices.map(projection.project)).insetBy(0.3)
            let scale = min(max(1,geometry.size.width-2*DS.Spacing.xl)/max(0.1,bounds.width),max(1,geometry.size.height-2*DS.Spacing.xl)/max(0.1,bounds.height))
            let offset = CGPoint(x:(geometry.size.width-bounds.width*scale)/2,y:(geometry.size.height-bounds.height*scale)/2)
            let map:(TechnicalPoint3)->CGPoint = { point in
                let p = projection.project(point)
                return .init(x:offset.x+(p.x-bounds.minX)*scale,y:geometry.size.height-offset.y-(p.y-bounds.minY)*scale)
            }
            ZStack {
                DS.ColorToken.surfaceGrouped.color
                Canvas { context,_ in
                    for (points,dashed) in [(face.vertices,true),(vertices,false)] {
                        guard let first = points.first else { continue }
                        var path = Path();path.move(to:map(first))
                        for point in points.dropFirst() { path.addLine(to:map(point)) };path.closeSubpath()
                        context.stroke(path,with:.color(dashed ? DS.ColorToken.textSecondary.color : DS.ColorToken.textPrimary.color),style:StrokeStyle(lineWidth:DS.Stroke.emphasis,dash:dashed ? [4,4] : []))
                    }
                }
                ForEach(vertices.indices,id:\.self) { i in
                    Text("\(i+1)").font(.caption.bold()).foregroundStyle(DS.ColorToken.onAccent.color)
                        .frame(width:DS.IconSize.medium.rawValue,height:DS.IconSize.medium.rawValue)
                        .background(DS.ColorToken.accent.color,in:Circle()).position(map(vertices[i]))
                        .accessibilityLabel("Corner \(i+1)")
                        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("spatial-face-draft")).onChanged { value in
                            if starts[i] == nil { starts[i] = vertices[i] }
                            guard let start = starts[i] else { return }
                            let delta = Point2D(x:value.translation.width/scale,y:-value.translation.height/scale)
                            if let moved = projection.moved(start,by:delta,along:axis) { vertices[i] = moved }
                        }.onEnded { _ in starts.removeValue(forKey:i) })
                }
            }.coordinateSpace(name:"spatial-face-draft")
        }.frame(height:320)
    }
}
