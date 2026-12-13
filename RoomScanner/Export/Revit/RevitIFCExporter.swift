import Foundation

enum RevitIFCExporter {
    enum Failure: LocalizedError {
        case invalid(String)
        var errorDescription: String? {
            switch self { case .invalid(let reason): return "IFC export: "+reason }
        }
    }
    static func export(house: House?, technicalRooms: [RevitTechnicalRoomInput] = [],
                       options: RevitExportOptions = .init(),envelopeFloor:ProjectLayoutRevision.Floor? = nil,acceptedFloors:[ProjectLayoutRevision.Floor] = [],acceptedRevision:Int? = nil,acceptedStairLinks:[ProjectStairLink] = []) throws -> Data {
        guard options.includeArchitecture || options.includeMEP else { throw Failure.invalid("Select architecture or MEP") }
        guard house != nil || (options.includeMEP && !technicalRooms.isEmpty) else { throw Failure.invalid("No survey selected") }
        // JSONEncoder rejects NaN and infinity before STEP number serialization.
        let encoder = JSONEncoder()
        if let house {
            _ = try encoder.encode(house)
            let ids = house.allRooms.map(\.id)
            guard Set(ids).count == ids.count else { throw Failure.invalid("Duplicate room identity") }
            for room in house.allRooms {
                let points = room.floorPolygon + room.walls.flatMap { [$0.start,$0.end] } + room.openings.map(\.center) + [room.transform.translation]
                guard points.allSatisfy({ abs($0.x) < 100_000 && abs($0.y) < 100_000 }),
                      room.walls.allSatisfy({ $0.height < 100_000 && $0.thickness < 100_000 }),
                      Set(room.walls.map(\.id)).count == room.walls.count,
                      Set(room.openings.map(\.id)).count == room.openings.count else {
                    throw Failure.invalid("Invalid or duplicate room geometry")
                }
            }
        }
        for input in technicalRooms {
            _ = try encoder.encode(input.document)
            try TechnicalAnnotationHistory.validate(input.document)
        }
        guard options.storeyElevations.values.allSatisfy(\.isFinite) else { throw Failure.invalid("Invalid storey elevation") }
        let keys = technicalRooms.map { $0.document.room.id.uuidString }.sorted()
        guard Set(keys).count == keys.count else { throw Failure.invalid("Duplicate technical room") }
        let model = IFCModel(options:options,key:house?.id.uuidString ?? keys.joined(separator:"/"),name:house?.name ?? "Technical room survey")
        if let acceptedRevision,let house {
            model.properties(model.project,key:house.id.uuidString+"/revision",name:"AcceptedLayoutIdentity",values:[("ProjectID","IFCTEXT(\(IFCWriter.text(house.id.uuidString)))"),("Revision","IFCINTEGER(\(acceptedRevision))")])
        }
        for floor in acceptedFloors {
            let storey = model.storey(floor.order,elevation:floor.elevation ?? 0,method:floor.elevation == nil ? "Unknown building datum; local floor coordinates" : "Accepted floor elevation",identity:floor.id,name:floor.name)
            model.properties(storey,key:floor.id.uuidString,name:"AcceptedLayout",values:[("FloorID","IFCTEXT(\(IFCWriter.text(floor.id.uuidString)))")])
            if let corrections = floor.fieldPlacementCorrections,!corrections.isEmpty {
                let ids = corrections.map { $0.id.uuidString }.joined(separator:",")
                model.properties(storey,key:floor.id.uuidString+"/fieldPlacement",name:"Bau_FieldPlacement",values:[
                    ("CorrectionIDs","IFCTEXT(\(IFCWriter.text(ids)))"),
                    ("Method","IFCLABEL('userConfirmedFieldThicknessPlacement')"),
                    ("Source","IFCLABEL('entered')"),("AccuracyMm","$"),
                    ("DeviceValidationPending","IFCBOOLEAN(.T.)"),
                    ("Evidence","IFCTEXT('Field constraint, not independent feature registration; full records in accepted-layout.json')")])
            }
            if floor.elevation == nil { model.warnings.append(floor.name+": building elevation unknown; local floor datum retained.") }
        }
        if let house {
            var features:[Int:[ArchitecturalFeature]] = [:]
            for floor in acceptedFloors { features[floor.order] = floor.architecturalFeatures ?? [] }
            var spaceShapes:[UUID:Int] = [:]
            var spaceVolumes:[UUID:Double] = [:]
            for floor in acceptedFloors {
                for (id,space) in RevitEnvelopeMapper.closedSpaces(floor,model:model) {
                    spaceShapes[id] = space.shape;spaceVolumes[id] = space.volume
                }
            }
            try RevitHouseMapper.map(house,model:model,options:options,featuresByStory:features,spaceShapes:spaceShapes,spaceVolumes:spaceVolumes)
        }
        if options.includeMEP {
            for input in technicalRooms.sorted(by: { $0.document.room.id.uuidString < $1.document.room.id.uuidString }) {
                try RevitTechnicalMapper.map(input,house:house,model:model,options:options)
            }
        }
        if options.includeArchitecture,let envelopeFloor { try RevitEnvelopeMapper.map(envelopeFloor,model:model) }
        var stairProducts:[UUID:Int] = [:]
        for floor in acceptedFloors where options.includeArchitecture {
            try RevitEnvelopeMapper.map(floor,model:model)
            RevitArchitecturalFeatureMapper.map(floor,model:model)
            for (id,product) in RevitStairMapper.map(floor,model:model) {
                guard stairProducts[id] == nil else { throw Failure.invalid("Duplicate stair feature identity across floors") }
                stairProducts[id] = product
            }
        }
        if options.includeArchitecture { RevitStairMapper.connect(acceptedStairLinks,products:stairProducts,model:model) }
        model.finish()
        return model.writer.data(timestamp:options.timestamp)
    }
    /// A single project/building contains every selected accepted floor once.
    /// Export indices are local routing keys; stable storey identity is Floor.id.
    static func export(projectLayout revision:ProjectLayoutRevision,projectName:String,options:RevitExportOptions = .init()) throws -> Data {
        try revision.validate()
        guard !revision.floors.isEmpty else { throw Failure.invalid("No accepted floors selected") }
        var options = options;options.includeMEP = false
        var floors:[ProjectLayoutRevision.Floor] = [],stories:[Story] = []
        let ordered = revision.floors.sorted { $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order }
        for (index,original) in ordered.enumerated() {
            guard original.house.stories.count <= 1 else { throw Failure.invalid("An accepted floor contains multiple storeys") }
            var floor = original;floor.order = index
            var rooms = floor.architecturalHouse.allRooms
            for i in rooms.indices { rooms[i].story = index }
            stories.append(.init(index:index,rooms:rooms))
            options.storeyElevations[index] = floor.elevation ?? 0
            floors.append(floor)
        }
        let house = House(id:revision.projectID,name:projectName,stories:stories)
        return try export(house:house,options:options,acceptedFloors:floors,acceptedRevision:revision.revision,acceptedStairLinks:revision.stairLinks ?? [])
    }

}
