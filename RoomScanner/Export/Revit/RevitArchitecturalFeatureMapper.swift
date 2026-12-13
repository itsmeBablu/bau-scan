import Foundation

/// Confirmed overhead details use the same footprint and vertical interval as
/// project meshes. Original scan walls remain in the accepted evidence JSON.
enum RevitArchitecturalFeatureMapper {
    static func map(_ floor:ProjectLayoutRevision.Floor,model:IFCModel) {
        for feature in (floor.architecturalFeatures ?? []).sorted(by:{$0.id.uuidString < $1.id.uuidString}) where [.overheadBeam,.column].contains(feature.kind) {
            guard let beam = ArchitecturalFeatureGeometry.beam(feature) ?? ArchitecturalFeatureGeometry.column(feature) else {
                model.warnings.append("Beam "+feature.id.uuidString+": confirmed footprint or vertical extent unavailable; solid omitted. Original observations retained.")
                continue
            }
            let key = floor.id.uuidString+(feature.kind == .column ? "/column/" : "/beam/")+beam.id.uuidString
            let shape = model.extrusion(model.polygon(beam.footprint),length:beam.top-beam.bottom)
            let product = model.product(feature.kind == .column ? "IFCCOLUMN" : "IFCBEAM",key:key,name:feature.kind == .column ? "Confirmed pillar" : "Confirmed overhead beam",
                placement:model.placement(.init(x:0,y:0,z:(floor.elevation ?? 0)+beam.bottom)),shape:shape,
                suffix:model.writer.schema == .ifc4 ? (feature.kind == .column ? ",.COLUMN." : ",.BEAM.") : "")
            model.elements[floor.order,default:[]].append(product)
            let sourceIDs = feature.sourceElementIDs.map(\.uuidString).sorted().joined(separator:",")
            model.properties(product,key:key,name:"Bau_Provenance",values:[
                ("Source","IFCLABEL('entered')"),("Method","IFCTEXT('Manually confirmed architectural classification, footprint and vertical extent')"),
                ("AccuracyMm","$"),("DeviceValidationPending","IFCBOOLEAN(.T.)"),
                ("FeatureID","IFCTEXT(\(IFCWriter.text(beam.id.uuidString)))"),
                ("SourceElementIDs","IFCTEXT(\(IFCWriter.text(sourceIDs)))"),
                ("BottomAboveFloorM","IFCLENGTHMEASURE(\(IFCWriter.number(beam.bottom)))"),
                ("TopAboveFloorM","IFCLENGTHMEASURE(\(IFCWriter.number(beam.top)))")])
        }
    }
}
