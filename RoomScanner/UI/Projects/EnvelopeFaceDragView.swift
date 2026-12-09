import SwiftUI

/// Dragging edits the numeric draft in the selected face's own plane. The
/// existing shared-corner/host checks still control whether Apply is available.
struct EnvelopeFaceDragView:View {
    let face:ArchitecturalEnvelope.Face
    @Binding var vertices:[TechnicalPoint3]
    @State private var dragStarts:[Int:CGPoint] = [:]
    var body:some View {
        if let projection = EnvelopeFaceProjection(face) {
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
