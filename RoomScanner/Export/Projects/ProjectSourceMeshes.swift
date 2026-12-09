import Foundation

/// Optional evidence delivery. Original session coordinates are deliberately
/// separate from accepted architectural geometry; never substitute one for it.
enum ProjectSourceMeshes {
    struct Mesh {
        var source:ProjectReference
        var roomID:UUID?
        var name:String
        var fileExtension:String
        var data:Data
    }
    struct Snapshot { var meshes:[Mesh] = [];var unavailable:[String] = [] }
    static func snapshot(_ revision:ProjectLayoutRevision,entries:[ProjectLibraryEntry]) throws -> Snapshot {
        let refs = Set(revision.floors.flatMap(\.sources)+revision.floors.compactMap { $0.envelopeRegistration?.source })
        var result = Snapshot(),total = 0
        func append(_ data:Data,source:ProjectReference,roomID:UUID?,name:String,ext:String) throws {
            total += data.count
            guard data.count <= 128*1_048_576,total <= 256*1_048_576 else { throw CocoaError(.fileReadTooLarge) }
            result.meshes.append(.init(source:source,roomID:roomID,name:name,fileExtension:ext,data:data))
        }
        for ref in refs.sorted(by:{$0.id < $1.id}) {
            try Task.checkCancellation()
            guard let entry = entries.first(where:{$0.reference == ref}) else { throw CocoaError(.fileNoSuchFile) }
            let before = result.meshes.count
            try RoomPackage.coordinatedRead(at:entry.url) { package in
                if ref.kind == .room {
                    let file = package.appendingPathComponent(FileLayout.PackageFile.usdzMesh)
                    if FileManager.default.fileExists(atPath:file.path) {
                        try append(SafePackageRead.data(file,root:package,maximum:128*1_048_576),source:ref,roomID:ref.itemID,name:entry.title,ext:"usdz")
                    }
                } else if ref.kind == .house {
                    let house = try JSONDecoder().decode(House.self,from:SafePackageRead.data(package.appendingPathComponent(FileLayout.HousePackageFile.house),root:package))
                    let ids = Set(house.allRooms.map { $0.sourceCaptureID ?? $0.id })
                    for id in ids.sorted(by:{$0.uuidString < $1.uuidString}) {
                        let file = package.appendingPathComponent("rooms/"+id.uuidString+".roomscan/"+FileLayout.PackageFile.usdzMesh)
                        if FileManager.default.fileExists(atPath:file.path) {
                            try append(SafePackageRead.data(file,root:package,maximum:128*1_048_576),source:ref,roomID:id,name:entry.title+"-"+id.uuidString,ext:"usdz")
                        }
                    }
                } else if ref.kind == .technicalRoom {
                    let data = try SafePackageRead.data(package.appendingPathComponent("capture.json"),root:package,maximum:256*1_048_576)
                    let journal = try JSONDecoder().decode(TechnicalCaptureJournal.self,from:data)
                    try journal.validate()
                    if let snapshot = TechnicalSavedMeshGeometry.latest(in:journal.meshes) {
                        let mesh = try TechnicalSavedMeshGeometry(snapshot:snapshot,reference:nil)
                        try append(TechnicalMeshExporter.obj(mesh),source:ref,roomID:nil,name:entry.title,ext:"obj")
                    }
                }
            }
            if result.meshes.count == before { result.unavailable.append(ref.id+": no source mesh was saved") }
        }
        return result
    }
}
