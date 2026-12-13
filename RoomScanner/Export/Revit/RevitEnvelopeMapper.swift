import Foundation

enum RevitEnvelopeMapper {
    static func spaceScope(_ entity:Int,key:String,qualified:Bool,model:IFCModel) {
        let method = qualified ? "Closed observed envelope; derived geometric volume" : "Floor footprint extruded to maximum observed wall height; surrogate volume"
        model.properties(entity,key:key+"/spaceScope",name:"SurveySpaceGeometry",values:[
            ("Method","IFCTEXT(\(IFCWriter.text(method)))"),
            ("ClosedEnvelopeQualified","IFCBOOLEAN(\(qualified ? ".T." : ".F."))"),
            ("AccuracyMm","$"),("FieldVerified","IFCBOOLEAN(.F.)")])
    }
    struct ClosedSpace {
        var shape:Int
        var volume:Double
    }
    static func closedSpaceShape(_ floor:ProjectLayoutRevision.Floor,model:IFCModel) -> Int? {
        guard floor.architecturalHouse.allRooms.count == 1 else { return nil }
        return closedSpaces(floor,model:model).values.first?.shape
    }
    /// Multiple spaces qualify only when every accepted room has its own closed
    /// observed shell. Shared-roof clipping and inferred dividing caps are not
    /// supplied by a matching 2D footprint alone.
    static func closedSpaces(_ floor:ProjectLayoutRevision.Floor,model:IFCModel) -> [UUID:ClosedSpace] {
        let rooms = floor.architecturalHouse.allRooms
        guard !rooms.isEmpty,rooms.count<=100,let envelope = floor.envelope,
              envelope.faces.count<=2000,envelope.faces.reduce(0,{$0+$1.vertices.count})<=10_000,
              !(floor.architecturalFeatures ?? []).contains(where:{$0.kind == .stairOpening}),
              envelope.faces.allSatisfy({[.floor,.wall,.slope,.ceiling].contains($0.kind)}) else { return [:] }
        var components:[ArchitecturalEnvelope]
        if rooms.count == 1 { components = [envelope] }
        else {
            // Topological grouping only; never quantize the exported vertices.
            // Same numerical connectivity scale as envelope closure analysis.
            var parent = Array(envelope.faces.indices),owners:[String:Int] = [:]
            func root(_ i:Int) -> Int {
                var i = i
                while parent[i] != i { i = parent[i] }
                return i
            }
            for i in envelope.faces.indices {
                for p in envelope.faces[i].vertices {
                    guard [p.x,p.y,p.z].allSatisfy({$0.isFinite && abs($0)<100_000}) else { return [:] }
                    let key = [p.x,p.y,p.z].map {String(($0/0.001).rounded())}.joined(separator:",")
                    if let other = owners[key] { parent[root(i)] = root(other) }
                    else { owners[key] = i }
                }
            }
            let groups = Dictionary(grouping:envelope.faces.indices,by:root)
            components = groups.values.map { indices in .init(faces:indices.sorted().map {envelope.faces[$0]}) }
        }
        guard components.count == rooms.count else { return [:] }
        var matched:[UUID:ArchitecturalEnvelope] = [:]
        for component in components {
            guard component.analyze().volume != nil else { return [:] }
            let bases = component.faces.filter {$0.kind == .floor}
            guard !bases.isEmpty,bases.allSatisfy({$0.vertices.allSatisfy {abs($0.y)<1e-6}}) else { return [:] }
            let footprints = bases.map {$0.vertices.map {Point2D(x:$0.x,y:-$0.z)}}
            let sum = footprints.reduce(0){$0+Polygon2D.area($1)}
            let candidates = rooms.filter { room in
                let boundary = room.floorPolygon.map(room.transform.apply),area = Polygon2D.area(boundary)
                return abs(sum-area)<1e-6 && abs(Polygon2D.unionArea(footprints)-area)<1e-6 &&
                    abs(footprints.reduce(0){$0+Polygon2D.intersectionArea([$1,boundary])}-area)<1e-6
            }
            guard candidates.count == 1,let room = candidates.first,matched[room.id] == nil else { return [:] }
            matched[room.id] = component
        }
        let boundaries = rooms.map {room in room.floorPolygon.map(room.transform.apply)}
        // Separately closed overlapping shells must not become double-counted
        // room volumes on one floor.
        guard abs(boundaries.reduce(0){$0+Polygon2D.area($1)}-Polygon2D.unionArea(boundaries))<1e-6 else { return [:] }
        var result:[UUID:ClosedSpace] = [:]
        for id in matched.keys.sorted(by:{$0.uuidString<$1.uuidString}) {
            guard let component = matched[id],let volume = component.analyze().volume else { return [:] }
            result[id] = .init(shape:closedShape(component,model:model),volume:volume)
        }
        return result
    }
    private static func closedShape(_ envelope:ArchitecturalEnvelope,model:IFCModel) -> Int {
        var signed = 0.0
        for face in envelope.faces {
            let p = face.vertices
            for i in 1..<(p.count-1) {
                let a=p[0],b=p[i],c=p[i+1]
                signed += (a.x*(b.y*c.z-b.z*c.y)+a.y*(b.z*c.x-b.x*c.z)+a.z*(b.x*c.y-b.y*c.x))/6
            }
        }
        let faces = envelope.faces.map { face -> Int in
            let vertices = signed<0 ? Array(face.vertices.reversed()) : face.vertices
            let loop = model.writer.add("IFCPOLYLOOP",IFCWriter.refs(vertices.map {model.point(IFCModel.ifc($0))}))
            let bound = model.writer.add("IFCFACEOUTERBOUND","#\(loop),.T.")
            return model.writer.add("IFCFACE","(#\(bound))")
        }
        let shell = model.writer.add("IFCCLOSEDSHELL",IFCWriter.refs(faces))
        let solid = model.writer.add("IFCFACETEDBREP","#\(shell)")
        let representation = model.writer.add("IFCSHAPEREPRESENTATION","#\(model.context),'Body','Brep',(#\(solid))")
        return model.writer.add("IFCPRODUCTDEFINITIONSHAPE","$,$,(#\(representation))")
    }
    static func map(_ floor:ProjectLayoutRevision.Floor,model:IFCModel) throws {
        guard let envelope = floor.envelope else { return }
        _ = model.storey(floor.order,elevation:floor.elevation ?? 0,method:floor.elevation == nil ? "Unknown building datum" : "Accepted floor elevation")
        func location() -> Int { model.placement(.init(x:0,y:0,z:floor.elevation ?? 0)) }
        for face in envelope.faces {
            let polygons = try EnvelopeOpeningCuts.polygons(face:face,openings:floor.inclinedOpenings ?? [])
            guard !polygons.isEmpty else { continue }
            let shape = surfaceShape(polygons,model:model)
            let type:String,suffix:String
            if !face.inferred && face.kind == .wall {
                type = "IFCWALL";suffix = model.writer.schema == .ifc4 ? ",.NOTDEFINED." : ""
            }
            else if !face.inferred && face.kind == .slope { type = "IFCSLAB";suffix = ",.ROOF." }
            else if !face.inferred && face.kind == .ceiling { type = "IFCCOVERING";suffix = ",.CEILING." }
            else if !face.inferred && face.kind == .floor { type = "IFCCOVERING";suffix = ",.FLOORING." }
            else { type = "IFCBUILDINGELEMENTPROXY";suffix = model.writer.schema == .ifc4 ? ",.NOTDEFINED." : ",.ELEMENT." }
            let product = model.product(type,key:face.id.uuidString,name:"Interior "+face.kind.rawValue,placement:location(),shape:shape,suffix:suffix)
            model.elements[floor.order,default:[]].append(product)
            model.properties(product,key:face.id.uuidString+"/evidence",name:"CaptureEvidence",values:[("SourceFaceID","IFCTEXT(\(IFCWriter.text(face.id.uuidString)))"),("Inferred","IFCBOOLEAN(\(face.inferred ? ".T." : ".F."))")])
            model.properties(product,key:face.id.uuidString+"/scope",name:"InteriorSurveyScope",values:[("Representation","IFCLABEL('Observed interior surface; structural thickness unknown')"),("ExteriorConstructionVerified","IFCBOOLEAN(.F.)")])
            for opening in floor.inclinedOpenings ?? [] where opening.confirmed && opening.hostFaceID == face.id {
                let measurement = try opening.measure(host:face)
                let openingShape = surfaceShape([opening.corners],model:model)
                let key = opening.id.uuidString
                let void = model.product("IFCOPENINGELEMENT",key:key+"/void",name:opening.isDoor ? "Observed door opening" : "Roof-window opening",placement:location(),shape:openingShape,suffix:model.writer.schema == .ifc4 ? ",.OPENING." : "")
                model.writer.add("IFCRELVOIDSELEMENT","\(IFCWriter.guid(key+"/host")),#\(model.owner),$,$,#\(product),#\(void)")
                let vertical = face.kind == .wall
                let extra = model.writer.schema == .ifc4 ? (opening.isDoor ? ",.DOOR.,.NOTDEFINED.,$" : (vertical ? ",.WINDOW.,.SINGLE_PANEL.,$" : ",.SKYLIGHT.,.SINGLE_PANEL.,$")) : ""
                let window = model.product(opening.isDoor ? "IFCDOOR" : "IFCWINDOW",key:key,name:opening.isDoor ? "Observed polygon door" : (vertical ? "Observed dormer/wall window" : "Roof window"),placement:location(),shape:surfaceShape([opening.corners],model:model),suffix:",\(IFCWriter.number(measurement.height)),\(IFCWriter.number(measurement.width))"+extra)
                model.writer.add("IFCRELFILLSELEMENT","\(IFCWriter.guid(key+"/fill")),#\(model.owner),$,$,#\(void),#\(window)")
                model.elements[floor.order,default:[]].append(window)
                model.properties(window,key:key+"/identity",name:"CaptureEvidence",values:[("OpeningID","IFCTEXT(\(IFCWriter.text(key)))"),("HostFaceID","IFCTEXT(\(IFCWriter.text(face.id.uuidString)))"),("RevealDepthVerified","IFCBOOLEAN(.F.)"),("DimensionsAreOutlineBounds","IFCBOOLEAN(\(measurement.usesBoundingSpans ? ".T." : ".F."))")])
            }

        }
    }
    static func surfaceShape(_ polygons:[[TechnicalPoint3]],model:IFCModel) -> Int {
        let faces = polygons.map { polygon -> Int in
            let points = polygon.map { model.point(IFCModel.ifc($0)) }
            let loop = model.writer.add("IFCPOLYLOOP",IFCWriter.refs(points))
            let bound = model.writer.add("IFCFACEOUTERBOUND","#\(loop),.T.")
            return model.writer.add("IFCFACE","(#\(bound))")
        }
        let set = model.writer.add("IFCCONNECTEDFACESET",IFCWriter.refs(faces))
        let surface = model.writer.add("IFCFACEBASEDSURFACEMODEL","(#\(set))")
        let representation = model.writer.add("IFCSHAPEREPRESENTATION","#\(model.context),'Body','SurfaceModel',(#\(surface))")
        return model.writer.add("IFCPRODUCTDEFINITIONSHAPE","$,$,(#\(representation))")
    }

}
