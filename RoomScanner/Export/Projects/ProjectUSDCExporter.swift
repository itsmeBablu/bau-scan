import Foundation
import ModelIO
import SceneKit
import SceneKit.ModelIO
import simd

/// Native binary USD writer. No renamed text files or USDZ substitution.
enum ProjectUSDCExporter {
    enum Failure:Error { case unavailable, invalidOutput }
    static func write(_ revision:ProjectLayoutRevision,to destination:URL) throws {
        let packaged = destination.pathExtension.lowercased() == "usdz"
        try revision.validate()
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:scratch,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:scratch) }
        let result = MDLAsset();result.upAxis = SIMD3<Float>(0,1,0)
        for floor in revision.floors.sorted(by:{ $0.order < $1.order }) {
            let group = MDLObject();group.name = "floor_"+floor.id.uuidString.replacingOccurrences(of:"-",with:"_")
            // Resolve the complete floor once. Per-room rebuilding duplicates
            // party walls and loses the accepted opposing-face interpretation.
            let file = scratch.appendingPathComponent(floor.id.uuidString+".obj")
            var mesh = PlanMeshBuilder().traceable(floor.architecturalHouse,floorID:floor.id,floorName:floor.name)
            if let elevation = floor.elevation { for i in mesh.positions.indices { mesh.positions[i].y += Float(elevation) } }
            try MeshWriters.obj(mesh,name:floor.id.uuidString).write(to:file)
            let imported = MDLAsset(url:file)
            var roomGroups:[UUID:MDLObject] = [:]
            for room in floor.architecturalHouse.allRooms {
                let roomGroup = MDLObject();roomGroup.name = "room_"+room.id.uuidString.replacingOccurrences(of:"-",with:"_")
                roomGroups[room.id] = roomGroup;group.addChild(roomGroup)
            }
            for i in 0..<imported.count {
                let object = imported.object(at:i)
                if let id = floor.architecturalHouse.allRooms.first(where:{object.name.contains($0.id.uuidString)})?.id,let roomGroup = roomGroups[id] { roomGroup.addChild(object) }
                else { group.addChild(object) }
            }
            if let envelope = floor.envelope {
                let file = scratch.appendingPathComponent(floor.id.uuidString+"-envelope.obj")
                try EnvelopeOBJWriter.data(envelope,openings:floor.inclinedOpenings ?? [],elevation:floor.elevation ?? 0).write(to:file)
                let imported = MDLAsset(url:file)
                let envelopeGroup = MDLObject();envelopeGroup.name = "interior_envelope"
                for i in 0..<imported.count { envelopeGroup.addChild(imported.object(at:i)) }
                group.addChild(envelopeGroup)
            }
            result.add(group)
        }
        // SceneKit's native USD writer authors explicit metre metadata;
        // Model I/O's direct USDC writer omits it on the tested SDK.
        let scene = SCNScene(mdlAsset:result)
        scene.setAttribute([SCNSceneSourceAssetUnitNameKey:"meter",SCNSceneSourceAssetUnitMeterKey:1.0],forKey:SCNSceneSourceAssetUnitKey)
        guard scene.write(to:destination,options:nil,delegate:nil,progressHandler:nil) else { throw Failure.invalidOutput }
        let handle = try FileHandle(forReadingFrom:destination);defer { try? handle.close() }
        let header = try handle.read(upToCount:8) ?? Data()
        guard packaged ? header.starts(with:[0x50,0x4b,0x03,0x04]) : header == Data("PXR-USDC".utf8) else { throw Failure.invalidOutput }
    }
}
