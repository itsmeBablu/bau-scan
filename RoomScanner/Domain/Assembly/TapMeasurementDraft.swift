import Foundation

/// One explicitly started, unaligned measurement session. Never borrows capture IDs.
struct TapMeasurementDraft {
    enum Failure:Error { case inactive,limit,degenerate,invalidTarget }
    private(set) var session = ElementMeasurement.Session(alignment:.unbound)
    struct Association { var snapshot:ElementReview.Snapshot;var elementID:UUID?;var quantity:ElementMeasurement.Quantity;var sources:[ProjectReference] }
    private(set) var association:Association?
    private(set) var active = true
    private(set) var first:ElementMeasurement.Hit?
    private(set) var repeats:[ElementMeasurement.Repeat] = []
    mutating func add(_ hit:ElementMeasurement.Hit) throws {
        guard active else { throw Failure.inactive }
        try hit.validate()
        guard repeats.count < 20 else { throw Failure.limit }
        guard let start = first else { first = hit;return }
        let distance = start.position.distance(to:hit.position)
        guard distance >= 0.01,distance < 100_000,hit.frameTime >= start.frameTime else { throw Failure.degenerate }
        repeats.append(.init(metres:distance,source:.tap,method:ElementMeasurement.Source.tap.method,hits:[start,hit]))
        first = nil
    }
    mutating func bind(_ preview:TapMeasurementAlignment.Preview,elementID:UUID?,quantity:ElementMeasurement.Quantity,sources:[ProjectReference]) throws {
        guard active,first == nil,repeats.isEmpty,association == nil,session.id == preview.session.id,session.createdAt == preview.session.createdAt,
              sources.count <= 200,Set(sources).count == sources.count else { throw Failure.inactive }
        let room = preview.snapshot.room
        switch quantity {
        case .wallLength:guard room.walls.filter({$0.id == elementID}).count == 1 else { throw Failure.invalidTarget }
        case .openingWidth,.openingHeight,.sillHeight:guard room.openings.filter({$0.id == elementID}).count == 1 else { throw Failure.invalidTarget }
        case .clearCeilingHeight:guard elementID == nil else { throw Failure.invalidTarget }
        }
        session = preview.session;association = .init(snapshot:preview.snapshot,elementID:elementID,quantity:quantity,sources:sources)
    }
    /// Explicitly discards only an unsaved association, retaining raw repeats.
    mutating func clearAssociation() {
        association = nil;first = nil
        session.alignment = .unbound;session.snapshotID = nil;session.matches = [];session.pose = nil;session.maximumResidual = nil
    }
    mutating func clearPoint() { first = nil }
    mutating func invalidate() { active = false;first = nil }
    func observation(quantity:ElementMeasurement.Quantity) throws -> ElementMeasurement.Observation {
        guard !repeats.isEmpty else { throw Failure.degenerate }
        let values = repeats.map(\.metres).sorted(),middle = values.count/2
        let median = values.count%2 == 0 ? (values[middle-1]+values[middle])/2 : values[middle]
        if let association {
            guard association.quantity == quantity else { throw Failure.invalidTarget }
            return .init(sessionID:session.id,snapshotID:association.snapshot.id,roomID:association.snapshot.room.id,elementID:association.elementID,sources:association.sources,quantity:quantity,metres:median,source:.tap,method:ElementMeasurement.Source.tap.method,repeats:repeats)
        }
        return .init(sessionID:session.id,quantity:quantity,metres:median,source:.tap,method:ElementMeasurement.Source.tap.method,repeats:repeats,unresolvedReason:"Measurement session is not aligned to a saved room")
    }
}
