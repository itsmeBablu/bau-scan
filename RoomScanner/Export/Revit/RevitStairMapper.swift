import Foundation

/// Surveyed flight/elevated-landing surfaces; level landings own their floor
/// partition with explicitly assumed display slab depth. No fabricated treads
/// or measured structural thickness is inferred.
enum RevitStairMapper {
    static func map(_ floor:ProjectLayoutRevision.Floor,model:IFCModel) -> [UUID:Int] {
        var products:[UUID:Int] = [:]
        let house = floor.architecturalHouse,rooms = house.allRooms
        let pieces = ArchitecturalFloorPieces.labelledPieces(house:house,features:floor.architecturalFeatures ?? [])
        for feature in floor.architecturalFeatures ?? [] where [.stairFlight,.landing].contains(feature.kind) {
            guard let points = ObservedStairSurface.vertices(feature) else {
                model.warnings.append("Stair feature "+feature.id.uuidString+": confirmed surface heights/boundary incomplete; geometry omitted.")
                continue
            }
            let polygons = surfacePolygons(feature,observed:points,floorPieces:pieces)
            guard !polygons.isEmpty else {
                model.warnings.append("Stair landing "+feature.id.uuidString+": no owned floor surface remains after void/overlap resolution; geometry omitted.")
                continue
            }
            let key = floor.id.uuidString+"/stair/"+feature.id.uuidString
            let levelLanding = feature.kind == .landing && abs(feature.bottomAboveFloor ?? .infinity) < 0.001
            let shape:Int
            if levelLanding {
                let owned = pieces.filter { $0.landingID == feature.id }
                let solids = owned.compactMap { piece -> (profile:Int,bottom:Double,length:Double)? in
                    guard let room = rooms.first(where:{$0.id == piece.roomID}) else { return nil }
                    let thickness = room.displayFloorSlabThickness
                    return (profile:model.polygon(piece.polygon),bottom:-thickness,length:thickness)
                }
                guard solids.count == owned.count else { continue }
                shape = model.extrusions(solids)
            } else { shape = RevitEnvelopeMapper.surfaceShape(polygons,model:model) }
            let placement = model.placement(.init(x:0,y:0,z:floor.elevation ?? 0))
            let product:Int
            if feature.kind == .landing {
                product = model.product("IFCSLAB",key:key,name:"Observed stair landing",placement:placement,shape:shape,suffix:",.LANDING.")
                model.elements[floor.order,default:[]].append(product)
            } else {
                let stair = model.product("IFCSTAIR",key:key+"/assembly",name:"Surveyed stair",placement:placement,shape:nil,suffix:",.NOTDEFINED.")
                let suffix = ",$,$,$,$"+(model.writer.schema == .ifc4 ? ",.NOTDEFINED." : "")
                product = model.product("IFCSTAIRFLIGHT",key:key,name:"Observed flight envelope",placement:model.placement(.init(x:0,y:0,z:floor.elevation ?? 0)),shape:shape,suffix:suffix)
                model.aggregate(parent:stair,children:[product],key:key+"/flight")
                model.elements[floor.order,default:[]].append(stair)
            }
            let representation = levelLanding ? "Level landing floor partition with assumed presentation slab thickness; structural thickness unknown" : "Observed surface envelope only; treads, risers and structural thickness unknown"
            model.properties(product,key:key,name:"Bau_Provenance",values:[
                ("Source","IFCLABEL('entered')"),("Method","IFCTEXT('Manually confirmed footprint and endpoint heights')"),
                ("AccuracyMm","$"),("DeviceValidationPending","IFCBOOLEAN(.T.)"),
                ("FeatureID","IFCTEXT(\(IFCWriter.text(feature.id.uuidString)))"),
                ("Representation","IFCTEXT(\(IFCWriter.text(representation)))")])
            if levelLanding {
                model.properties(product,key:key+"/presentation",name:"Bau_PresentationGeometry",values:[
                    ("ThicknessSource","IFCLABEL('assumed room display slab thickness; not measured structural thickness')"),
                    ("FloorAreaPartitionedOnce","IFCBOOLEAN(.T.)"),
                    ("StructuralThicknessVerified","IFCBOOLEAN(.F.)"),
                    ("AccuracyMm","$")])
                let depth = pieces.filter { $0.landingID == feature.id }.compactMap { piece in rooms.first(where:{$0.id == piece.roomID})?.displayFloorSlabThickness }.max() ?? FloorPlan.defaultFloorSlabThickness
                for opening in floor.architecturalFeatures ?? [] where opening.kind == .stairOpening && opening.source == .manuallyConfirmed {
                    guard Polygon2D.intersectionArea([feature.footprint,opening.footprint]) > 1e-8 else { continue }
                    let voidKey = key+"/void/"+opening.id.uuidString
                    let voidShape = model.extrusion(model.polygon(opening.footprint),length:depth*1.02)
                    let void = model.product("IFCOPENINGELEMENT",key:voidKey,name:"Confirmed landing stairwell opening",
                        placement:model.placement(.init(x:0,y:0,z:(floor.elevation ?? 0)-depth*1.01)),shape:voidShape,
                        suffix:model.writer.schema == .ifc4 ? ",.OPENING." : "")
                    model.writer.add("IFCRELVOIDSELEMENT","\(IFCWriter.guid(voidKey+"/host")),#\(model.owner),$,$,#\(product),#\(void)")
                }
            }
            products[feature.id] = product
        }
        return products
    }
    /// Surveyed level landings are trimmed by the same voids and ownership
    /// partition as OBJ/USD. Elevated landings keep their observed surface.
    static func surfacePolygons(_ feature:ArchitecturalFeature,observed:[TechnicalPoint3],floorPieces:[ArchitecturalFloorPieces.LabelledPiece]) -> [[TechnicalPoint3]] {
        if feature.kind == .landing,abs(feature.bottomAboveFloor ?? .infinity) < 0.001 {
            return floorPieces.filter { $0.landingID == feature.id }.map { piece in
                piece.polygon.map { .init(x:$0.x,y:0,z:-$0.y) }
            }
        }
        return [observed]
    }
    static func connect(_ links:[ProjectStairLink],products:[UUID:Int],model:IFCModel) {
        for link in links {
            guard let lower = products[link.lowerLandingID],let upper = products[link.upperLandingID] else {
                model.warnings.append("Stair link "+link.id.uuidString+": a landing has no verified surface geometry.");continue
            }
            model.writer.add("IFCRELCONNECTSELEMENTS","\(IFCWriter.guid(link.id.uuidString)),#\(model.owner),'Surveyed stair connection',$,$,#\(lower),#\(upper)")
            if let flight = link.flightID.flatMap({products[$0]}) {
                model.writer.add("IFCRELCONNECTSELEMENTS","\(IFCWriter.guid(link.id.uuidString+"/lower")),#\(model.owner),$,$,$,#\(lower),#\(flight)")
                model.writer.add("IFCRELCONNECTSELEMENTS","\(IFCWriter.guid(link.id.uuidString+"/upper")),#\(model.owner),$,$,$,#\(flight),#\(upper)")
            }
        }
    }
}
