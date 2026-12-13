import Foundation

/// Approved independent evidence, never a geometry override by recording alone.
enum ElementMeasurement {
    enum Failure:Error { case invalid,stale }
    enum Quantity:String,Codable,CaseIterable { case wallLength,openingWidth,openingHeight,sillHeight,clearCeilingHeight }
    enum Source:String,Codable {
        case laser,manual,tap
        var method:String { switch self { case .laser:return "enteredLaser";case .manual:return "enteredManual";case .tap:return "twoFreshHitsDistance" } }
    }
    enum HitMethod:String,Codable { case depth,plane }
    enum Alignment:String,Codable { case unbound,confirmedRigid }
    struct Hit:Codable,Equatable {
        var position:TechnicalPoint3
        var normal:TechnicalPoint3?
        var method:HitMethod
        var frameID:UUID
        var frameTime:Double
        var ageSeconds:Double
        var trackingStable:Bool
        func validate() throws {
            guard valid(position),normal.map(valid) ?? true,frameTime.isFinite,frameTime >= 0,
                  ageSeconds.isFinite,(0...0.5).contains(ageSeconds),trackingStable else { throw Failure.invalid }
            if let normal {
                let length = normal.distance(to:.init(x:0,y:0,z:0))
                guard (0.95...1.05).contains(length) else { throw Failure.invalid }
            }
        }
    }
    struct Pose:Codable,Equatable {
        /// Three rotation columns, Y-up metres; no scale/shear.
        var columns:[TechnicalPoint3]
        var translation:TechnicalPoint3
        init(_ fit:EnvelopeRegistration.Result) {
            columns = (0..<3).map { let c = fit.rotation[$0];return .init(x:c.x,y:c.y,z:c.z) }
            translation = .init(x:fit.translation.x,y:fit.translation.y,z:fit.translation.z)
        }
        func apply(_ p:TechnicalPoint3) -> TechnicalPoint3 {
            .init(x:translation.x+columns[0].x*p.x+columns[1].x*p.y+columns[2].x*p.z,
                  y:translation.y+columns[0].y*p.x+columns[1].y*p.y+columns[2].y*p.z,
                  z:translation.z+columns[0].z*p.x+columns[1].z*p.y+columns[2].z*p.z)
        }
    }
    struct Session:Codable,Equatable,Identifiable {
        var id = UUID()
        var createdAt = Date()
        var alignment:Alignment
        var snapshotID:UUID?
        var matches:[EnvelopeRegistration.Match] = []
        var pose:Pose?
        var maximumResidual:Double?
        func validate(snapshots:[ElementReview.Snapshot]) throws {
            guard createdAt.timeIntervalSince1970.isFinite else { throw Failure.invalid }
            if alignment == .unbound {
                guard snapshotID == nil,matches.isEmpty,pose == nil,maximumResidual == nil else { throw Failure.invalid }
            } else {
                guard let snapshotID,snapshots.contains(where:{$0.id == snapshotID}),let pose,pose.columns.count == 3,
                      pose.columns.allSatisfy(valid),valid(pose.translation),let maximumResidual,maximumResidual.isFinite,(0...0.05).contains(maximumResidual) else { throw Failure.invalid }
                let fit = try EnvelopeRegistration.solve(matches)
                guard abs(fit.maximumResidual-maximumResidual) < 1e-8 else { throw Failure.invalid }
                for point:TechnicalPoint3 in [.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:0,y:1,z:0),.init(x:0,y:0,z:1)] {
                    guard pose.apply(point).distance(to:fit.apply(point)) < 1e-8 else { throw Failure.invalid }
                }
            }
        }
    }
    struct Repeat:Codable,Equatable {
        var metres:Double
        var source:Source
        var method:String
        var hits:[Hit] = []
    }
    struct Observation:Codable,Equatable,Identifiable {
        var id = UUID()
        var createdAt = Date()
        var sessionID:UUID?
        var snapshotID:UUID?
        var roomID:UUID?
        var elementID:UUID?
        var sources:[ProjectReference] = []
        var quantity:Quantity
        /// Median of retained repeats, not a physical accuracy estimate.
        var metres:Double
        var source:Source
        var method:String
        var repeats:[Repeat]
        var unresolvedReason:String?
        var accuracyMm:Double? = nil
        var deviceValidationPending = true
        var repeatSpread:Double? {
            guard let low = repeats.map(\.metres).min(),let high = repeats.map(\.metres).max() else { return nil }
            return high-low
        }
    }
    struct Document:Codable,Equatable {
        var schemaVersion = 1
        var projectID:UUID
        var revision = 0
        var snapshots:[ElementReview.Snapshot] = []
        var sessions:[Session] = []
        var observations:[Observation] = []
        func validate() throws {
            guard schemaVersion == 1,revision >= 0,revision < Int.max,sessions.count <= 100,observations.count <= 2000,
                  Set(sessions.map(\.id)).count == sessions.count,Set(observations.map(\.id)).count == observations.count else { throw Failure.invalid }
            var review = ElementReview.Document(projectID:projectID);review.snapshots = snapshots;try review.validate()
            for session in sessions { try session.validate(snapshots:snapshots) }
            for observation in observations {
                guard observation.createdAt.timeIntervalSince1970.isFinite,observation.accuracyMm == nil,observation.deviceValidationPending,
                      observation.method == observation.source.method,
                      (1...20).contains(observation.repeats.count),observation.metres.isFinite,observation.metres < 100_000,
                      observation.metres > 0 || (observation.quantity == .sillHeight && observation.metres == 0),
                      observation.sources.count <= 200,Set(observation.sources).count == observation.sources.count,
                      (observation.unresolvedReason?.utf8.count ?? 0) <= 2000,
                      observation.unresolvedReason.map({!$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}) ?? true else { throw Failure.invalid }
                let values = observation.repeats.map(\.metres).sorted()
                let middle = values.count/2,median = values.count%2 == 0 ? (values[middle-1]+values[middle])/2 : values[middle]
                guard abs(median-observation.metres) < 1e-8 else { throw Failure.invalid }
                for value in observation.repeats {
                    guard value.source == observation.source,value.method == value.source.method,value.metres.isFinite,value.metres < 100_000,
                          value.metres > 0 || (observation.quantity == .sillHeight && value.metres == 0) else { throw Failure.invalid }
                    if observation.source == .tap {
                        guard value.hits.count == 2,abs(value.hits[0].position.distance(to:value.hits[1].position)-value.metres) < 1e-8 else { throw Failure.invalid }
                        for hit in value.hits { try hit.validate() }
                    } else { guard value.hits.isEmpty else { throw Failure.invalid } }
                }
                if observation.source == .tap {
                    guard let sessionID = observation.sessionID,let session = sessions.first(where:{$0.id == sessionID}) else { throw Failure.invalid }
                    if session.alignment == .unbound {
                        guard observation.snapshotID == nil,observation.roomID == nil,observation.elementID == nil,observation.sources.isEmpty,
                              let reason = observation.unresolvedReason,!reason.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw Failure.invalid }
                        continue
                    }
                    guard session.snapshotID == observation.snapshotID else { throw Failure.invalid }
                } else { guard observation.sessionID == nil else { throw Failure.invalid } }
                guard let snapshot = snapshots.first(where:{$0.id == observation.snapshotID}),snapshot.room.id == observation.roomID else { throw Failure.invalid }
                switch observation.quantity {
                case .wallLength:guard snapshot.room.walls.filter({$0.id == observation.elementID}).count == 1 else { throw Failure.invalid }
                case .openingWidth,.openingHeight,.sillHeight:guard snapshot.room.openings.filter({$0.id == observation.elementID}).count == 1 else { throw Failure.invalid }
                case .clearCeilingHeight:guard observation.elementID == nil else { throw Failure.invalid }
                }
            }
        }
    }
    private static func valid(_ p:TechnicalPoint3) -> Bool { [p.x,p.y,p.z].allSatisfy({$0.isFinite && abs($0) < 100_000}) }
}

extension ElementMeasurement {
    enum Mapping:Equatable { case exactSavedID,unbound,historical }
    static func mapping(_ observation:Observation,in document:Document,to floor:ProjectLayoutRevision.Floor) -> Mapping {
        guard let snapshotID = observation.snapshotID else { return .unbound }
        guard observation.unresolvedReason == nil,
              let snapshot = document.snapshots.first(where:{$0.id == snapshotID}),snapshot.floorID == floor.id,
              floor.observationHouse.allRooms.filter({$0.id == observation.roomID}).count == 1,
              floor.observationHouse.allRooms.first(where:{$0.id == observation.roomID}) == snapshot.room,
              observation.sources == floor.sources else { return .historical }
        return .exactSavedID
    }
}
