import Foundation

/// Confirmed overhead details use the same footprint and vertical interval as
/// project meshes. Original scan walls remain in the accepted evidence JSON.
enum RevitArchitecturalFeatureMapper {
    static func map(_ floor:ProjectLayoutRevision.Floor,model:IFCModel) {
        for feature in (floor.architecturalFeatures ?? []).sorted(by:{$0.id.uuidString < $1.id.uuidString}) where feature.kind == .overheadBeam {
            guard let beam = ArchitecturalFeatureGeometry.beam(feature) else {
                model.warnings.append("Beam "+feature.id.uuidString+": confirmed footprint or vertical extent unavailable; solid omitted. Original observations retained.")
                continue
            }
            let key = floor.id.uuidString+"/beam/"+beam.id.uuidString
            let shape = model.extrusion(model.polygon(beam.footprint),length:beam.top-beam.bottom)
            let product = model.product("IFCBEAM",key:key,name:"Confirmed overhead beam",
                placement:model.placement(.init(x:0,y:0,z:(floor.elevation ?? 0)+beam.bottom)),shape:shape,
                suffix:model.writer.schema == .ifc4 ? ",.BEAM." : "")
            model.elements[floor.order,default:[]].append(product)
            let sourceIDs = feature.sourceElementIDs.map(\.uuidString).sorted().joined(separator:",")
            model.properties(product,key:key,name:"Bau_Provenance",values:[
                ("Source","IFCLABEL('entered')"),("Method","IFCTEXT('Manually confirmed overhead classification, footprint and vertical extent')"),
                ("AccuracyMm","$"),("DeviceValidationPending","IFCBOOLEAN(.T.)"),
                ("FeatureID","IFCTEXT(\(IFCWriter.text(beam.id.uuidString)))"),
                ("SourceElementIDs","IFCTEXT(\(IFCWriter.text(sourceIDs)))"),
                ("BottomAboveFloorM","IFCLENGTHMEASURE(\(IFCWriter.number(beam.bottom)))"),
                ("TopAboveFloorM","IFCLENGTHMEASURE(\(IFCWriter.number(beam.top)))")])
        }
    }
}
