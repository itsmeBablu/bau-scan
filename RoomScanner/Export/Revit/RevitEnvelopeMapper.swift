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
        let matched = floor.closedRoomEnvelopes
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
