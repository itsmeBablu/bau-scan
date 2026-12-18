import SceneKit
import simd

enum StudioVisualStyle:String,CaseIterable {
    case realistic = "Realistic",paper = "Paper",pastel = "Pastel",wireframe = "Wireframe",shaded = "Shaded",hiddenLine = "Hidden line",clay = "Clay"
}

/// Native, bounded procedural models. These are design representations, not new scan evidence.
@MainActor enum StudioSceneBuilder {
    static func material(_ color: TechnicalPoint3,roughness: Double = 0.7,metal: Double = 0) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .physicallyBased
        m.diffuse.contents = platformColor(CGColor(red: color.x,green: color.y,blue: color.z,alpha: 1))
        m.roughness.contents = roughness; m.metalness.contents = metal
        return m
    }
    static func scene(_ document: SceneEditDocument,story: Int?,cutaway: Bool,decorated: Bool = true,showDimensions: Bool = false,dimensionSelection: UUID? = nil,visualStyle:StudioVisualStyle = .realistic) -> SCNScene {
        let interval = PerformanceTrace.begin("StudioSceneBuild")
        defer { interval.end() }
        let scene = SCNScene()
        let roomIDs = Set(document.architecturalShell.stories.filter { story == nil || $0.index == story }.flatMap(\.rooms).map(\.id))
        let rooms = document.architecturalShell.allRooms.filter { roomIDs.contains($0.id) }
        let floorMaterial = material(document.floorColor,roughness: 0.85)
        let finish = document.floorFinish ?? .wood
        let repeatMetres = document.floorPatternSize ?? (finish == .tile ? 0.3 : 0.72)
        if document.source != .technical && finish != .plain {
            floorMaterial.diffuse.contents = floorTexture(document.floorColor,tile: finish == .tile)
            floorMaterial.diffuse.wrapS = .repeat; floorMaterial.diffuse.wrapT = .repeat
            floorMaterial.diffuse.mipFilter = .linear
        }
        let wallMaterial = material(document.wallColor)
        var surfaces = StudioSurfaceDeduplicator()
        for level in Set(rooms.map(\.story)).sorted() {
            let levelRooms = rooms.filter { $0.story == level }
            let angle = document.source != .technical && finish == .wood ? FloorPatternDirection.angle(rooms: levelRooms) : 0
            if let floor = StudioFloorSlab.node(rooms: levelRooms,regions: document.floorRegions ?? [],material: floorMaterial,textureScale: repeatMetres,patternAngle: angle) { scene.rootNode.addChildNode(floor) }
        }
        var allVisibleWalls = Set<UUID>()
        var openings = StudioOpeningDeduplicator()
        for room in rooms {
            var visibleWalls = Set<UUID>()
            let roomCenter = room.transform.apply(room.bounds.center)
            for wall in room.walls where document.includesElement(wall.id) {
                let midpoint = room.transform.apply(wall.segment.midpoint)
                // Presentation cutaway only. Complete walls remain in the saved shell and exports.
                if cutaway && (midpoint.x-roomCenter.x)-(midpoint.y-roomCenter.y) > 0.15 { continue }
                visibleWalls.insert(wall.id)
            }
            allVisibleWalls.formUnion(visibleWalls)
            for wall in room.walls where visibleWalls.contains(wall.id) {
                let mesh = surfaces.clean(StudioWallProfile.mesh(wall,room: room,visible: visibleWalls))
                if !mesh.isEmpty { scene.rootNode.addChildNode(meshNode(mesh,material: wallMaterial,name: "shell:wall")) }
            }
            for opening in room.openings where opening.kind != .opening && document.includesElement(opening.wallID) {
                guard let box = WallGeometry().panelBox(opening,wall: room.wall(withID: opening.wallID)) else { continue }
                let midpoint = room.transform.apply(box.segment.midpoint)
                if cutaway && (midpoint.x-roomCenter.x)-(midpoint.y-roomCenter.y) > 0.15 { continue }
                guard openings.includes(opening,in: room) else { continue }
                if opening.kind == .window && document.source != .technical {
                    scene.rootNode.addChildNode(StudioWindowModel.make(opening,wall: room.wall(withID: opening.wallID),transform: room.transform,template: document.windowTemplate ?? .casement,angle: document.windowOpeningDegrees ?? 0)); continue
                }
                if opening.kind == .door && document.source != .technical {
                    scene.rootNode.addChildNode(StudioDoorModel.make(opening,wall: room.wall(withID: opening.wallID),transform: room.transform,template: document.doorTemplate ?? .single,angle: document.doorOpeningDegrees ?? 0)); continue
                }
                var mesh = TriangleMesh(); PlanMeshBuilder.addBox(box,transform: room.transform,to: &mesh)
                let m = material(opening.kind == .door ? .init(x: 0.57,y: 0.39,z: 0.24) : .init(x: 0.61,y: 0.77,z: 0.80),roughness: 0.3)
                scene.rootNode.addChildNode(meshNode(mesh,material: m,name: "shell:opening"))
            }
        }
        for item in document.presentationObjects where story == nil || item.story == story { scene.rootNode.addChildNode(model(item,technical: document.source == .technical,refinedTechnical: document.technicalTemplate != nil && document.technicalTemplate != .captured)) }
        if showDimensions { StudioDimensionOverlay.add(to: scene,document: document,rooms: rooms,visibleWalls: allVisibleWalls,selection: dimensionSelection) }
        if decorated {
            let night = document.source != .technical && document.lighting == .night
            let winter = document.source != .technical && document.season == .winter
            scene.background.contents = platformColor(CGColor(gray: night ? 0.09 : 0.87,alpha: 1))
            let ambient = SCNNode(); ambient.light = SCNLight(); ambient.light?.type = .ambient
            ambient.light?.intensity = night ? 220 : 400
            ambient.light?.color = platformColor(CGColor(red: 1,green: winter ? 0.87 : 0.96,blue: winter ? 0.73 : 0.94,alpha: 1))
            scene.rootNode.addChildNode(ambient)
            if document.source != .technical, visualStyle == .realistic {
                // Broad cool bounce opposite the key light reveals rounded
                // edges and surfaces otherwise lit only by flat ambient light.
                ambient.light?.intensity = night ? 175 : 300
                let fill = SCNNode()
                fill.light = SCNLight()
                fill.light?.type = .directional
                fill.light?.color = platformColor(CGColor(red:0.82,green:0.91,blue:1,alpha:1))
                fill.light?.intensity = night ? 95 : 260
                fill.eulerAngles = SCNVector3(-Double.pi/6,Double.pi*0.73,0)
                scene.rootNode.addChildNode(fill)
            }
            let light = SCNNode(); light.light = SCNLight(); light.light?.type = .directional
            light.light?.intensity = night ? 500 : 850; light.light?.castsShadow = document.source != .technical
            light.light?.shadowMode = .deferred; light.light?.shadowRadius = 6
            light.light?.shadowSampleCount = visualStyle == .realistic ? 12 : 8; light.light?.shadowMapSize = .init(width: 1024,height: 1024)
            light.light?.automaticallyAdjustsShadowProjection = true
            light.light?.shadowBias = 0.005
            light.light?.shadowColor = platformColor(CGColor(gray: 0,alpha: 0.24))
            light.eulerAngles = SCNVector3(-Double.pi/3,-Double.pi/5,0); scene.rootNode.addChildNode(light)
        }
        applyVisualStyle(visualStyle,to:scene)
        return scene
    }
    static func applyVisualStyle(_ style:StudioVisualStyle,to scene:SCNScene) {
        guard style != .realistic else { return }
        var outlined:[SCNNode] = []
        if style == .paper { scene.background.contents = platformColor(CGColor(gray:0.82,alpha:1)) }
        scene.rootNode.enumerateChildNodes { node,_ in
            if style == .paper,let light = node.light {
                light.color = platformColor(CGColor(gray:1,alpha:1))
                light.intensity = light.type == .ambient ? 400 : 900
            }
            guard let geometry = node.geometry,node.name?.hasPrefix("dimension") != true else { return }
            if style == .wireframe || style == .hiddenLine || style == .paper {
                var parent:SCNNode? = node
                var furniture = false
                while let current = parent {
                    if current.name?.hasPrefix("object:") == true { furniture = true; break }
                    parent = current.parent
                }
                if !furniture && (style == .wireframe || style == .hiddenLine || node.name == "shell:wall") { outlined.append(node) }
            }
            geometry.materials = geometry.materials.map { original in
                let material = original.copy() as! SCNMaterial
                switch style {
                case .paper:
                    var ancestor:SCNNode? = node
                    var floor = false,wall = false
                    while let current = ancestor {
                        floor = floor || current.name?.hasPrefix("shell:floor") == true
                        wall = wall || current.name?.hasPrefix("shell:wall") == true
                        ancestor = current.parent
                    }
                    material.diffuse.contents = platformColor(CGColor(gray:floor ? 0.18 : (wall ? 0.88 : 0.98),alpha:1))
                    material.roughness.contents = 1; material.metalness.contents = 0
                    material.emission.contents = platformColor(CGColor(gray:0,alpha:1))
                    material.lightingModel = .lambert
                case .pastel:
                    if let color = material.diffuse.contents as? AppPlatformColor {
                        #if os(iOS)
                        var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0
                        if color.getRed(&r,green:&g,blue:&b,alpha:&a) { material.diffuse.contents = platformColor(CGColor(red:r*0.5+0.5,green:g*0.5+0.5,blue:b*0.5+0.5,alpha:a)) }
                        #else
                        if let rgb = color.usingColorSpace(.deviceRGB) { material.diffuse.contents = platformColor(CGColor(red:rgb.redComponent*0.5+0.5,green:rgb.greenComponent*0.5+0.5,blue:rgb.blueComponent*0.5+0.5,alpha:rgb.alphaComponent)) }
                        #endif
                    }
                    material.roughness.contents = 0.9; material.metalness.contents = 0
                case .wireframe, .hiddenLine:
                    material.fillMode = .fill; material.lightingModel = .constant
                    // Hidden-line surfaces are an invisible depth prepass. A
                    // white wall fill obscured the line drawing in the old style.
                    material.colorBufferWriteMask = []
                    material.writesToDepthBuffer = style == .hiddenLine
                    material.readsFromDepthBuffer = style == .hiddenLine
                    material.isDoubleSided = true
                case .clay:
                    material.diffuse.contents = platformColor(CGColor(red:0.76,green:0.68,blue:0.57,alpha:1))
                    material.lightingModel = .lambert; material.roughness.contents = 1; material.metalness.contents = 0
                case .shaded:
                    material.lightingModel = .lambert; material.roughness.contents = 1; material.metalness.contents = 0
                case .realistic: break
                }
                return material
            }
            if style == .hiddenLine { node.renderingOrder = -10; node.castsShadow = false }
        }
        if style == .wireframe || style == .hiddenLine {
            for object in scene.rootNode.childNodes where object.name?.hasPrefix("object:") == true {
                var parts:[SCNNode] = []
                object.enumerateChildNodes { node,_ in if node.geometry != nil { parts.append(node) } }
                // Preserve visible legs/handles and use actual bevel topology;
                // outlining ideal SCNBox cages around rounded parts looked like
                // stacked cubes. Depth testing hides internal/intersecting edges.
                for part in parts.prefix(128) {
                    guard let geometry = part.geometry,let edges = styleEdges(geometry) else { continue }
                    if style == .wireframe { edges.materials.forEach { $0.readsFromDepthBuffer = false } }
                    let line = SCNNode(geometry:edges); line.name = "style:objectEdges"
                    line.renderingOrder = 2; line.castsShadow = false; part.addChildNode(line)
                }
            }
        }
        for node in outlined {
            guard let geometry = node.geometry,let edges = faceEdges(geometry) else { continue }
            if style == .wireframe { edges.materials.forEach { $0.readsFromDepthBuffer = false } }
            if style == .paper { edges.materials.first?.diffuse.contents = platformColor(CGColor(gray:0.4,alpha:1)) }
            let ink = SCNNode(geometry:edges); ink.name = "style:faceEdges"; ink.renderingOrder = 2; ink.castsShadow = false
            node.addChildNode(ink)
        }
    }
    static func styleEdges(_ geometry:SCNGeometry) -> SCNGeometry? {
        if let box = geometry as? SCNBox,box.chamferRadius > 0 {
            return faceEdges(geometry)
        }
        return primitiveEdges(geometry) ?? faceEdges(geometry)
    }
    /// Native primitives use their physical local dimensions, never a surrounding
    /// object bounding cage or a triangle tessellation.
    static func primitiveEdges(_ geometry:SCNGeometry) -> SCNGeometry? {
        var points:[SCNVector3] = []
        var indices:[Int32] = []
        if let box = geometry as? SCNBox {
            let x = Float(box.width/2),y = Float(box.height/2),z = Float(box.length/2)
            points = [SCNVector3(-x,-y,-z),SCNVector3(x,-y,-z),SCNVector3(x,y,-z),SCNVector3(-x,y,-z),SCNVector3(-x,-y,z),SCNVector3(x,-y,z),SCNVector3(x,y,z),SCNVector3(-x,y,z)]
            indices = [0,1,1,2,2,3,3,0,4,5,5,6,6,7,7,4,0,4,1,5,2,6,3,7]
        } else if let cylinder = geometry as? SCNCylinder {
            let count = 24,r = Float(cylinder.radius),h = Float(cylinder.height/2)
            for y in [-h,h] {
                for i in 0..<count {
                    let angle = Float(i)*2*Float.pi/Float(count)
                    points.append(SCNVector3(cos(angle)*r,y,sin(angle)*r))
                }
            }
            for offset in [0,count] { for i in 0..<count { indices += [Int32(offset+i),Int32(offset+(i+1)%count)] } }
            indices += [0,Int32(count),Int32(count/2),Int32(count+count/2)]
        } else { return nil }
        let edges = SCNGeometry(sources:[SCNGeometrySource(vertices:points)],elements:[SCNGeometryElement(indices:indices,primitiveType:.line)])
        let material = SCNMaterial(); material.lightingModel = .constant
        material.diffuse.contents = platformColor(CGColor(gray:0.22,alpha:1))
        material.readsFromDepthBuffer = true; material.writesToDepthBuffer = false
        edges.materials = [material]; return edges
    }
    /// Weld coincident mesh vertices and retain boundaries/creases only. Flat
    /// triangle diagonals disappear; curved tessellation stays visually quiet.
    static func faceEdges(_ geometry:SCNGeometry) -> SCNGeometry? {
        guard let source = geometry.sources(for:.vertex).first,source.usesFloatComponents,
              source.bytesPerComponent == 4,source.componentsPerVector >= 3,source.vectorCount <= 200_000 else { return nil }
        var vertices:[SIMD3<Float>] = [],weld:[String:Int] = [:],mapping:[Int] = []
        source.data.withUnsafeBytes { bytes in
            for i in 0..<source.vectorCount {
                let offset = source.dataOffset+i*source.dataStride
                guard offset+12 <= bytes.count else { return }
                let p = SIMD3(bytes.loadUnaligned(fromByteOffset:offset,as:Float.self),bytes.loadUnaligned(fromByteOffset:offset+4,as:Float.self),bytes.loadUnaligned(fromByteOffset:offset+8,as:Float.self))
                guard p.x.isFinite,p.y.isFinite,p.z.isFinite else { return }
                let key = "\(Int((p.x*10000).rounded()))/\(Int((p.y*10000).rounded()))/\(Int((p.z*10000).rounded()))"
                if let index = weld[key] { mapping.append(index) }
                else { weld[key] = vertices.count; mapping.append(vertices.count); vertices.append(p) }
            }
        }
        guard mapping.count == source.vectorCount else { return nil }
        struct Edge:Hashable { let a:Int; let b:Int }
        var edges:[Edge:[SIMD3<Float>]] = [:]
        for element in geometry.elements where element.primitiveType == .triangles {
            guard element.primitiveCount <= 200_000 else { continue }
            let indices:[Int] = element.data.withUnsafeBytes { bytes in
                (0..<(element.primitiveCount*3)).compactMap { i in
                    let offset = i*element.bytesPerIndex
                    guard offset+element.bytesPerIndex <= bytes.count else { return nil }
                    switch element.bytesPerIndex {
                    case 1:return Int(bytes.load(fromByteOffset:offset,as:UInt8.self))
                    case 2:return Int(bytes.loadUnaligned(fromByteOffset:offset,as:UInt16.self))
                    case 4:return Int(bytes.loadUnaligned(fromByteOffset:offset,as:UInt32.self))
                    default:return nil
                    }
                }
            }
            guard indices.count == element.primitiveCount*3 else { continue }
            for i in stride(from:0,to:indices.count,by:3) {
                guard indices[i..<i+3].allSatisfy({ $0 < mapping.count }) else { continue }
                let triangle = indices[i..<i+3].map { mapping[$0] }
                let n = simd_cross(vertices[triangle[1]]-vertices[triangle[0]],vertices[triangle[2]]-vertices[triangle[0]])
                guard simd_length(n) > 0.000001 else { continue }
                let normal = simd_normalize(n)
                for (a,b) in [(triangle[0],triangle[1]),(triangle[1],triangle[2]),(triangle[2],triangle[0])] {
                    edges[Edge(a:min(a,b),b:max(a,b)),default:[]].append(normal)
                }
            }
        }
        let kept = edges.filter { _,normals in normals.count == 1 || normals.dropFirst().contains { abs(simd_dot(normals[0],$0)) < 0.87 } }.keys.sorted { $0.a == $1.a ? $0.b < $1.b : $0.a < $1.a }
        guard !kept.isEmpty else { return nil }
        let points = vertices.map { SCNVector3($0.x,$0.y,$0.z) }
        let result = SCNGeometry(sources:[SCNGeometrySource(vertices:points)],elements:[SCNGeometryElement(indices:kept.flatMap { [Int32($0.a),Int32($0.b)] },primitiveType:.line)])
        let ink = SCNMaterial(); ink.lightingModel = .constant
        ink.diffuse.contents = platformColor(CGColor(gray:0.22,alpha:1)); ink.isDoubleSided = true
        ink.readsFromDepthBuffer = true; ink.writesToDepthBuffer = false
        result.materials = [ink]; return result
    }
    static func meshNode(_ mesh: TriangleMesh,material: SCNMaterial,name: String,textureScale: Double = 1.2) -> SCNNode {
        let source = SCNGeometrySource(vertices: mesh.positions.map { SCNVector3($0.x,$0.y,$0.z) })
        let normals = SCNGeometrySource(normals: mesh.normals.map { SCNVector3($0.x,$0.y,$0.z) })
        let indices = mesh.triangles.flatMap { [$0.x,$0.y,$0.z] }
        let uv = SCNGeometrySource(textureCoordinates: mesh.positions.map { CGPoint(x: Double($0.x)/textureScale,y: Double($0.z)/textureScale) })
        let geometry = SCNGeometry(sources: [source,normals,uv],elements: [SCNGeometryElement(indices: indices,primitiveType: .triangles)])
        geometry.materials = [material]
        let node = SCNNode(geometry: geometry); node.name = name; return node
    }
    private static func floorTexture(_ base: TechnicalPoint3,tile: Bool = false, continuous: Bool = false) -> CGImage? {
        guard let context = CGContext(data: nil,width: 512,height: 512,bitsPerComponent: 8,bytesPerRow: 2048,space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        if tile {
            context.setFillColor(CGColor(red: base.x,green: base.y,blue: base.z,alpha: 1)); context.fill(CGRect(x: 0,y: 0,width: 512,height: 512))
            // Deterministic tonal grain, presentation only; no bitmap assets or
            // randomness that would make exported scenes vary between renders.
            for index in 0..<512 {
                let x = (index * 137) % 512, y = (index * 293) % 512
                context.setFillColor(CGColor(gray: index.isMultiple(of: 2) ? 1 : 0,alpha: 0.025))
                context.fill(CGRect(x: x,y: y,width: 3,height: 3))
            }
            context.setStrokeColor(CGColor(gray: 0.35,alpha: 0.3)); context.setLineWidth(5); context.stroke(CGRect(x: 0,y: 0,width: 512,height: 512))
            return context.makeImage()
        }
        for row in 0..<4 {
            let variation = continuous ? 0 : Double(row%3-1)*0.025
            context.setFillColor(CGColor(red: min(1,max(0,base.x+variation)),green: min(1,max(0,base.y+variation)),blue: min(1,max(0,base.z+variation)),alpha: 1))
            context.fill(CGRect(x: 0,y: row*128,width: 512,height: 128))
            if !continuous {
                context.setStrokeColor(CGColor(gray: 0.12,alpha: 0.20)); context.setLineWidth(2)
                context.move(to: CGPoint(x: 0,y: row*128)); context.addLine(to: CGPoint(x: 512,y: row*128))
                let split = row%2 == 0 ? 170 : 350
                context.move(to: CGPoint(x: split,y: row*128)); context.addLine(to: CGPoint(x: split,y: (row+1)*128)); context.strokePath()
            }
            // Fine, periodic latewood grain with a different phase per board.
            for line in 0..<94 {
                let t = CGFloat(line) * 1.36
                let phase = Double(line) * 0.15 + Double(row) * 1.7
                let bend = CGFloat(sin(phase) * 3.7 + cos(phase * 0.41) * 2)
                let y = CGFloat(row * 128) + t
                context.setLineWidth(line.isMultiple(of: 7) ? 1.1 : 0.55)
                context.setStrokeColor(CGColor(gray:line.isMultiple(of:3) ? 1 : 0.08,alpha:continuous ? 0.13 : 0.065))
                context.move(to: CGPoint(x:0,y:y))
                context.addCurve(to: CGPoint(x:512,y:y),control1: CGPoint(x:160,y:y+bend),control2: CGPoint(x:345,y:y-bend))
                context.strokePath()
            }
        }
        return context.makeImage()
    }
    /// Project six regular grids onto x⁴ + y⁴ + z⁴ = 1. Matching edge
    /// normals keep the upholstered corners smooth at a fixed mesh cost.
    /// Lean and wrap are fractions of depth, independent of aspect ratio.
    private static func upholstery(_ size: SIMD3<Float>, lean: Float, wrap: Float) -> SCNGeometry {
        let steps = 8
        var positions = [SCNVector3](), normals = [SCNVector3]()
        var texture = [CGPoint](), indices = [UInt16]()
        let half = size * 0.5
        let core = 1 - abs(lean) - abs(wrap)
        for axis in 0..<3 {
            for sign: Float in [-1, 1] {
                for row in 0...steps {
                    for column in 0...steps {
                        let u = Float(column) / Float(steps), v = Float(row) / Float(steps)
                        var p = SIMD3<Float>.zero
                        p[axis] = sign
                        p[(axis+1)%3] = sign * (2*u-1)
                        p[(axis+2)%3] = 2*v-1
                        let square = p*p
                        p /= sqrt(sqrt(simd_dot(square,square)))
                        // Transform the gradient by the inverse transpose of the bend.
                        var n = p*p*p
                        n.z /= core
                        n.x -= 2*wrap*p.x*n.z
                        n.y -= lean*n.z
                        let normal = simd_normalize(n / half)
                        normals.append(SCNVector3(normal.x,normal.y,normal.z))
                        p.z = core*p.z + lean*p.y + wrap*p.x*p.x
                        let point = p * half
                        positions.append(SCNVector3(point.x,point.y,point.z))
                        texture.append(CGPoint(x:CGFloat(u),y:CGFloat(v)))
                        if row > 0 && column > 0 {
                            let end = UInt16(positions.count-1), start = end - UInt16(steps+2)
                            indices += [start,start+1,end,start,end,end-1]
                        }
                    }
                }
            }
        }
        return SCNGeometry(sources:[SCNGeometrySource(vertices:positions), SCNGeometrySource(normals:normals),
                                    SCNGeometrySource(textureCoordinates:texture)],
                           elements:[SCNGeometryElement(indices:indices,primitiveType:.triangles)])
    }

    private static let tableGrain = floorTexture(.init(x:0.98,y:0.98,z:0.98), continuous:true)
    /// Shared neutral weave preserves the editable tint.
    private static let weave: CGImage? = {
        guard let context = CGContext(data:nil,width:128,height:128,bitsPerComponent:8,bytesPerRow:512,
                                      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let base = context.data else { return nil }
        let pixels = base.assumingMemoryBound(to:UInt8.self)
        for y in 0..<128 { for x in 0..<128 {
            let grain = (x * 137 + y * 79 + x * y * 27) % 11
            let thread = ((x / 2 + y / 2) % 2 == 0 ? x : y) % 2
            let offset = (y * 128 + x) * 4
            let value = UInt8(232 + grain + thread * 13)
            pixels[offset] = value
            pixels[offset+1] = value
            pixels[offset+2] = value
            pixels[offset+3] = 255
        } }
        return context.makeImage()
    }()

    static func model(_ item: SceneEditObject,technical: Bool = false,refinedTechnical: Bool = false) -> SCNNode {
        let root = SCNNode(); root.name = "object:"+item.id.uuidString
        root.simdPosition = SIMD3(Float(item.position.x),Float(item.position.y),Float(item.position.z))
        root.simdOrientation = simd_quatf(vector: SIMD4<Float>(item.orientation.vector))
        let w = item.size.x,h = item.size.y,d = item.size.z
        let main = material(item.color,roughness: item.finish == .fabric ? 0.95 : item.finish == .metal ? 0.28 : 0.65,metal: item.finish == .metal ? 0.75 : 0)
        if technical && refinedTechnical {
            addTechnicalTemplate(item,to: root,material: main)
            return root
        }
        if technical {
            // Exact parametric envelope. No rounded-off corners or invented equipment details.
            let geometry: SCNGeometry
            if [SceneFurniture.pipe,.roundDuct,.cylinder,.tank].contains(item.family) {
                let cylinder = SCNCylinder(radius: w/2,height: h)
                cylinder.radialSegmentCount = 24; cylinder.heightSegmentCount = 1
                geometry = cylinder
            } else { geometry = SCNBox(width: w,height: h,length: d,chamferRadius: 0) }
            geometry.materials = [main]
            let child = SCNNode(geometry: geometry)
            if geometry is SCNCylinder { child.simdScale.z = Float(d/w) }
            root.addChildNode(child); return root
        }
        let cream = material(.init(x: 0.90,y: 0.87,z: 0.77),roughness: 0.8)
        let wood = material(.init(x: 0.51,y: 0.34,z: 0.22),roughness:0.48)
        func grain(_ surface: SCNMaterial) {
            surface.multiply.contents = tableGrain
            surface.multiply.mipFilter = .linear
        }
        grain(wood)
        if item.finish == .wood || (item.finish == .matte && [.table,.desk,.conferenceTable,.cabinet].contains(item.family)) {
            grain(main)
        } else if item.finish == .fabric {
            main.multiply.contents = weave
            main.multiply.mipFilter = .linear
        }
        let top = item.colorSource == .preset && item.finish == .matte ? wood : main
        func textile(_ factor: Double) -> SCNMaterial {
            guard item.finish == .fabric || item.finish == .matte else { return main }
            let cloth = material(.init(x:min(1,item.color.x * factor), y:min(1,item.color.y * factor),
                                       z:min(1,item.color.z * factor)), roughness:0.94)
            cloth.multiply.contents = weave
            cloth.multiply.mipFilter = .linear
            cloth.multiply.wrapS = .repeat
            cloth.multiply.wrapT = .repeat
            cloth.multiply.contentsTransform = SCNMatrix4MakeScale(2,2,1)
            return cloth
        }
        let dark = material(.init(x: 0.11,y: 0.14,z: 0.15),roughness: 0.3)
        let metal = material(.init(x: 0.65,y: 0.67,z: 0.68),roughness: 0.25,metal: 0.8)
        func box(_ x: Double,_ y: Double,_ z: Double,_ width: Double,_ height: Double,_ depth: Double,_ m: SCNMaterial? = nil,_ rounded: Bool = true) {
            let a = max(0.001,width*w),b = max(0.001,height*h),c = max(0.001,depth*d)
            let geometry = SCNBox(width: a,height: b,length: c,chamferRadius: rounded ? min(a,b,c)*0.16 : 0)
            geometry.chamferSegmentCount = 3; geometry.materials = [m ?? main]
            let node = SCNNode(geometry: geometry); node.position = SCNVector3(x*w,(y-0.5)*h,z*d); root.addChildNode(node)
        }
        func cushion(_ x:Double,_ y:Double,_ z:Double,_ sx:Double,_ sy:Double,_ sz:Double,_ fabric:SCNMaterial, lean:Float = 0, wrap:Float = 0) {
            let size = SIMD3(Float(sx*w), Float(sy*h), Float(sz*d))
            let shape = upholstery(size,lean:lean,wrap:wrap)
            shape.materials = [fabric]
            let node = SCNNode(geometry:shape)
            node.simdPosition = SIMD3(Float(x*w),Float((y-0.5)*h),Float(z*d))
            root.addChildNode(node)
        }
        func cylinder(_ x: Double,_ y: Double,_ z: Double,_ radius: Double,_ height: Double,_ m: SCNMaterial? = nil) {
            let geometry = SCNCylinder(radius: radius*min(w,d),height: height*h)
            geometry.radialSegmentCount = 20; geometry.heightSegmentCount = 1; geometry.materials = [m ?? main]
            let node = SCNNode(geometry: geometry); node.position = SCNVector3(x*w,(y-0.5)*h,z*d); root.addChildNode(node)
        }
        func legs(_ height: Double) {
            let radius = min(0.038, min(w,d)*0.047)
            let support = SCNCone(topRadius:radius,bottomRadius:radius*0.60,height:height*h)
            support.radialSegmentCount = 16
            let finish = item.finish == .metal || item.family == .table ? top : wood
            support.materials = [finish,finish,finish]
            for x in [-0.4,0.4] { for z in [-0.38,0.38] {
                let node = SCNNode(geometry:support.copy() as? SCNGeometry)
                node.position = SCNVector3(x*w,(height-1)*h/2,z*d)
                root.addChildNode(node)
            } }
        }
        switch item.family {
        case .car:
            box(0,0.35,0,0.98,0.34,0.94,nil,false)
            box(0,0.65,-0.04,0.82,0.34,0.48,dark)
            for x in [-0.44,0.44] { for z in [-0.30,0.30] {
                let wheel = SCNCylinder(radius:min(w*0.16,h*0.20),height:w*0.12)
                wheel.radialSegmentCount = 20; wheel.materials = [dark]
                let node = SCNNode(geometry:wheel); node.eulerAngles.z = .pi/2
                node.position = SCNVector3(x*w,-h*0.30,z*d); root.addChildNode(node)
            } }
            for x in [-0.32,0.32] { box(x,0.38,0.475,0.18,0.10,0.025,cream,false) }
        case .plant:
            cylinder(0,0.12,0,0.27,0.24,wood)
            cylinder(0,0.43,0,0.06,0.60,wood)
            let canopy = SCNSphere(radius:min(w,d)*0.47); canopy.segmentCount = 16; canopy.materials = [main]
            let node = SCNNode(geometry:canopy); node.simdPosition.y = Float(h*0.20)
            node.simdScale.y = Float(h*0.55/min(w,d)); root.addChildNode(node)
        case .stairs:
            for i in 0..<12 {
                let rise = Double(i+1)/12
                box(0,rise/2,-0.5+(Double(i)+0.5)/12,0.96,rise,1.0/12,wood,false)
            }
        case .sofa:
            legs(0.14)
            box(0,0.25,0,0.96,0.24,0.92,textile(0.84))
            box(0,0.565,-0.43,0.94,0.61,0.14,textile(0.86))
            let arm = min(0.15, max(0.055,0.14 / w))
            for x in [-0.5+arm/2,0.5-arm/2] { cushion(x,0.44,0,arm,0.59,0.98,textile(0.93)) }
            let count = max(1,min(4,Int((w/0.7).rounded())))
            let span = (1 - 2 * arm) / Double(count)
            let seat = textile(1.04), back = textile(0.97)
            for i in 0..<count {
                let x = -0.5 + arm + (Double(i)+0.5)*span
                cushion(x,0.445,0.085,span-0.003,0.21,0.83,seat)
                cushion(x,0.757,-0.263,span-0.003,0.486,0.30,back,lean:-0.23)
            }
        case .bed:
            legs(0.12)
            box(0,0.235,0,0.98,0.24,0.98,wood)
            box(0,0.455,0.02,0.94,0.20,0.94,cream)
            box(0,0.68,-0.46,0.98,0.64,0.08,textile(0.78))
            cushion(0,0.553,0.15,0.98,0.12,0.695,textile(1.03))
            box(0,0.606,-0.155,0.98,0.06,0.10,textile(1.12))
            for x in w >= 1.2 ? [-0.23,0.23] : [0] {
                cushion(x,0.63,-0.297,w >= 1.2 ? 0.425 : 0.79,0.165,0.19,cream,lean:-0.08)
            }
            box(0,0.621,0.32,0.99,0.042,0.20,textile(0.76))
        case .chair:
            legs(0.44)
            box(0,0.45,0,0.90,0.055,0.88,item.finish == .metal ? main : wood)
            cushion(0,0.509,0.045,1.0,0.11,0.91,textile(1.06))
            for x in [-0.39,0.39] { box(x,0.65,-0.36,0.065,0.46,0.075,item.finish == .metal ? main : wood) }
            cushion(0,0.835,-0.38,1,0.33,0.24,textile(0.98),lean:-0.14,wrap:0.42)
        case .table:
            legs(0.93)
            for z in [-0.38,0.38] { box(0,0.88,z,0.82,0.095,0.04,top) }
            for x in [-0.4,0.4] { box(x,0.88,0,0.025,0.095,0.76,top) }
            box(0,0.965,0,1,0.07,1,top)
        case .desk:
            box(0,0.96,0,1.0,0.08,1.0,top)
            box(-0.46,0.46,0,0.06,0.92,0.90,metal)
            box(0.46,0.46,0,0.06,0.92,0.90,metal)
            box(0,0.60,-0.42,0.86,0.50,0.04,main)
            box(0.30,0.44,0.05,0.28,0.80,0.75,main)
            box(0.30,0.65,0.44,0.12,0.03,0.03,metal)
            box(0.30,0.35,0.44,0.12,0.03,0.03,metal)
        case .officeChair:
            cylinder(0,0.08,0,0.08,0.08,dark)
            for i in 0..<5 {
                let a = Double(i) * 2 * .pi / 5
                let dx = sin(a) * 0.30, dz = cos(a) * 0.30
                let spoke = SCNBox(width:0.055*w,height:0.045*h,length:0.32*d,chamferRadius:0)
                spoke.materials = [dark]
                let node = SCNNode(geometry:spoke)
                node.simdEulerAngles.y = Float(atan2(dx*w,dz*d))
                node.simdPosition = SIMD3(Float(dx/2*w),Float(-0.42*h),Float(dz/2*d))
                node.simdScale.z = Float(hypot(dx*w,dz*d)/(0.30*d))
                root.addChildNode(node)
                cylinder(dx,0.032,dz,0.045,0.064,dark)
            }
            cylinder(0,0.25,0,0.05,0.30,metal)
            cushion(0,0.45,0.02,0.88,0.12,0.88,textile(1.0))
            box(0,0.66,-0.40,0.08,0.45,0.05,metal)
            cushion(0,0.74,-0.36,0.82,0.52,0.22,textile(0.93),lean:-0.18,wrap:0.42)
            box(-0.42,0.58,0.02,0.08,0.20,0.52,dark)
            box(0.42,0.58,0.02,0.08,0.20,0.52,dark)
        case .conferenceTable:
            box(0,0.95,0,1.0,0.10,1.0,top)
            box(-0.35,0.45,0,0.20,0.88,0.65,metal)
            box(0.35,0.45,0,0.20,0.88,0.65,metal)
            box(0,0.45,0,0.50,0.10,0.10,metal)
            box(0,0.99,0,0.35,0.02,0.18,dark)
        case .computer:
            box(0,0.50,0,0.96,0.96,0.96,dark)
            box(0,0.50,0.49,0.90,0.90,0.03,metal)
            box(0,0.85,0.51,0.15,0.05,0.02,material(.init(x: 0.2,y: 0.6,z: 0.9),roughness: 0.2))
            box(0,0.35,0.51,0.70,0.45,0.02,dark)
            box(-0.35,0.02,0,0.15,0.04,0.80,dark)
            box(0.35,0.02,0,0.15,0.04,0.80,dark)
        case .monitor:
            box(0,0.03,0,0.50,0.06,0.70,metal)
            box(0,0.30,-0.20,0.08,0.55,0.08,metal)
            box(0,0.60,0,1.0,0.76,0.10,dark)
            box(0,0.60,0.05,0.95,0.71,0.02,material(.init(x: 0.15,y: 0.22,z: 0.28),roughness: 0.1))
        case .bookshelf:
            box(-0.47,0.50,0,0.06,0.98,0.96,wood)
            box(0.47,0.50,0,0.06,0.98,0.96,wood)
            box(0,0.50,-0.46,0.92,0.98,0.04,wood)
            box(0,0.03,0,0.92,0.06,0.96,wood)
            box(0,0.97,0,0.92,0.06,0.96,wood)
            for i in 1...3 { box(0,Double(i)*0.24,0,0.90,0.04,0.92,wood) }
            box(-0.25,0.35,0.05,0.30,0.18,0.70,main)
            box(0.20,0.59,0.05,0.35,0.18,0.70,dark)
        case .whiteboard:
            cylinder(-0.46,0.48,0,0.03,0.94,metal)
            cylinder(0.46,0.48,0,0.03,0.94,metal)
            box(0,0.18,0,0.90,0.04,0.04,metal)
            box(-0.46,0.04,0,0.08,0.06,0.90,dark)
            box(0.46,0.04,0,0.08,0.06,0.90,dark)
            box(0,0.65,0,0.94,0.65,0.05,metal)
            box(0,0.65,0.03,0.90,0.60,0.02,material(.init(x: 0.95,y: 0.95,z: 0.96),roughness: 0.1))
            box(0,0.34,0.08,0.75,0.02,0.10,metal)
        case .television:
            box(0,0.56,0,1,0.88,0.65,dark); box(0,0.56,0.34,0.92,0.78,0.03,material(.init(x: 0.18,y: 0.27,z: 0.31),roughness: 0.2))
            box(0,0.12,0,0.10,0.20,0.35,metal); box(0,0.03,0,0.50,0.06,0.85,dark)
        case .cabinet,.refrigerator,.stove,.washer,.electricalPanel,.shower:
            box(0,0.50,-0.03,1,1,0.94)
            if item.family == .stove { box(0,0.99,0,0.94,0.02,0.92,dark); box(0,0.47,0.47,0.78,0.48,0.04,dark) }
            else if item.family == .washer { cylinder(0,0.5,0,0.24,0.05,metal); box(0,0.5,0.47,0.62,0.60,0.04,dark) }
            else {
                let modules = item.family == .cabinet ? max(1,min(12,Int((w/0.6).rounded()))) : 1
                for i in 0..<modules {
                    let x = -0.5+(Double(i)+0.5)/Double(modules)
                    box(x,0.51,0.46,0.96/Double(modules),0.90,0.04,main)
                    box(x+0.27/Double(modules),0.62,0.49,min(0.03,0.025/w),0.18,0.02,metal)
                }
            }
        case .sink,.bathtub:
            box(0,0.15,0,1,0.30,1,cream)
            for x in [-0.45,0.45] { box(x,0.64,0,0.10,0.72,1,cream) }
            for z in [-0.45,0.45] { box(0,0.64,z,0.80,0.72,0.10,cream) }
        case .toilet:
            cylinder(0,0.28,0.12,0.32,0.55,cream); box(0,0.53,0.1,0.83,0.12,0.7,cream)
            box(0,0.73,-0.34,0.88,0.54,0.30,cream)
        case .radiator:
            let count = max(3,min(24,Int(w/0.06)))
            for i in 0..<count { box(-0.5+(Double(i)+0.5)/Double(count),0.5,0,0.88/Double(count),1,1,cream) }
        case .boiler,.tank:
            cylinder(0,0.50,0,0.48,0.88)
            box(0,0.57,0.47,0.24,0.16,0.04,dark)
            cylinder(0,0.95,0,0.40,0.10,cream); cylinder(0,0.05,0,0.40,0.10,metal)
        case .pump: cylinder(0,0.5,0,0.40,0.75); box(0,0.20,0,0.95,0.16,0.95,metal)
        case .manifold:
            box(0,0.7,0,1,0.12,0.4,metal); box(0,0.3,0,1,0.12,0.4,metal)
            for i in 0..<6 { cylinder(-0.42+Double(i)*0.168,0.5,0,0.045,0.9,metal) }
        case .pipe,.roundDuct,.cylinder: cylinder(0,0.5,0,0.5,1)
        case .rectangularDuct,.box: box(0,0.5,0,1,1,1,nil,item.family != .rectangularDuct)
        }
        return root
    }
    /// Generic bounded parts within the measured envelope; no inferred ports or ratings.
    private static func addTechnicalTemplate(_ item: SceneEditObject,to root: SCNNode,material: SCNMaterial) {
        let w = item.size.x,h = item.size.y,d = item.size.z
        func box(_ width: Double,_ height: Double,_ depth: Double,_ y: Double = 0,_ x: Double = 0,_ z: Double = 0) {
            let node = SCNNode(geometry: SCNBox(width: width,height: height,length: depth,chamferRadius: 0))
            node.geometry?.materials = [material]; node.position = SCNVector3(x,y,z); root.addChildNode(node)
        }
        func cylinder(_ width: Double,_ height: Double,_ depth: Double,_ y: Double = 0,_ x: Double = 0) {
            let geometry = SCNCylinder(radius: width/2,height: height); geometry.radialSegmentCount = 24
            let node = SCNNode(geometry: geometry); node.geometry?.materials = [material]
            node.simdScale.z = Float(depth/width); node.position = SCNVector3(x,y,0); root.addChildNode(node)
        }
        switch item.family {
        case .tank,.pipe,.roundDuct,.cylinder: cylinder(w,h,d)
        case .boiler:
            box(w,h*0.94,d,h*0.03); box(w*0.8,h*0.06,d*0.8,-h*0.47)
        case .pump:
            cylinder(w,h*0.75,d,h*0.125); box(w,h*0.25,d,-h*0.375)
        case .manifold:
            for y in [-h*0.25,h*0.25] {
                let geometry = SCNCylinder(radius: d/2,height: w); geometry.radialSegmentCount = 20
                let node = SCNNode(geometry: geometry); node.geometry?.materials = [material]
                node.simdScale.x = Float(min(h*0.2,d)/d); node.eulerAngles.z = .pi/2; node.simdPosition.y = Float(y)
                root.addChildNode(node)
            }
            for i in 0..<4 { cylinder(min(w*0.1,d*0.3),h,min(d*0.3,w*0.1),0,(-0.36+Double(i)*0.24)*w) }
        case .radiator:
            box(w,h,d*0.25,0,0,-d*0.375)
            let count = max(3,min(24,Int(w/0.06)))
            for i in 0..<count { box(w/Double(count)*0.75,h,d*0.75,0,(-0.5+(Double(i)+0.5)/Double(count))*w,d*0.125) }
        case .electricalPanel:
            box(w,h,d)
            // An inset generic door outline, not a claim about the real enclosure.
            let outline = SCNNode(geometry: SCNPlane(width: w*0.88,height: h*0.88))
            let line = SCNMaterial(); line.lightingModel = .constant; line.fillMode = .lines
            line.diffuse.contents = platformColor(CGColor(gray: 0.25,alpha: 1)); line.readsFromDepthBuffer = false
            outline.geometry?.materials = [line]; outline.simdPosition.z = Float(d/2); outline.castsShadow = false; root.addChildNode(outline)
        default: box(w,h,d)
        }
    }
}
