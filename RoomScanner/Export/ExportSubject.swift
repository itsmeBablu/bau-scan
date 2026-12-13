import Foundation

/// Export subject: a room (`.roomscan`) or house (`.housescan`). Downstream
/// (`ExportService`, export sheet, drag-and-drop, README) operates on this type.
struct ExportSubject: Equatable {
    enum Kind: Equatable { case room, house }
    var kind: Kind
    var id: UUID
    var name: String
    var createdAt: Date
    var house: House
    /// Parametric USDZ model from package, if present.
    var usdzURL: URL?
    /// Raw scan mesh (iPhone rooms only).
    var usdzMeshURL: URL?
    var sourcePackageURL: URL? = nil

    /// Transient only: freezes one source/accepted-layout choice for all files
    /// in an export. Never stored in a native scan package.
    enum LayoutSnapshot:Equatable { case unread,original,accepted(ProjectLayoutRevision,ElementMeasurement.Document?) }
    var layoutSnapshot:LayoutSnapshot = .unread
    var acceptedLayout:ProjectLayoutRevision? {
        if case .accepted(let value,_) = layoutSnapshot { return value };return nil
    }
    var acceptedMeasurementEvidence:ElementMeasurement.Document? {
        if case .accepted(_,let value) = layoutSnapshot { return value };return nil
    }
    func resolvingAcceptedLayout() throws -> Self {
        guard case .unread = layoutSnapshot else { return self }
        var result = self;result.layoutSnapshot = .original
        guard let root = sourcePackageURL,
              let revision = try ProjectLayoutStore.read(root:root,projectID:house.id)?.current else { return result }
        guard revision.floors.count == 1,let floor = revision.floors.first,floor.house.id == house.id else {
            throw ProjectLayoutStore.Failure.invalid
        }
        var rendered = floor.architecturalHouse
        // A plan drag may show one level; preserve its drawing selection. Native
        // model export keeps the complete accepted house, as source USDZ did.
        let selected = Set(house.stories.map(\.index))
        rendered.stories.removeAll { !selected.contains($0.index) }
        guard !rendered.stories.isEmpty else { throw ProjectLayoutStore.Failure.stale }
        rendered.name = name
        var evidence:ElementMeasurement.Document?
        if revision.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}) {
            let document = try ElementMeasurementStore.read(root:root,projectID:revision.projectID)
            try ElementDimensionOverride.validateEvidence(revision,document:document)
            evidence = document
        }
        result.house = rendered;result.layoutSnapshot = .accepted(revision,evidence)
        return result
    }

    init(record: RoomRecord, house: House, packageURL: URL?) {
        kind = .room; id = record.id; name = record.name; createdAt = record.createdAt; self.house = house
        sourcePackageURL = packageURL
        usdzURL = packageURL.flatMap { RoomPackage.usdzURL(in: $0) }
        usdzMeshURL = packageURL.flatMap { RoomPackage.usdzMeshURL(in: $0) }
    }

    init(record: RoomRecord, plan: FloorPlan, packageURL: URL?) {
        self.init(record: record, house: House(room: plan), packageURL: packageURL)
        house.id = plan.id
    }

    init(record: HouseRecord, house: House, packageURL: URL?) {
        kind = .house; id = record.id; name = record.name; createdAt = record.createdAt; self.house = house
        sourcePackageURL = packageURL
        usdzURL = packageURL.flatMap { HousePackage.usdzURL(in: $0) }
        usdzMeshURL = nil
    }
}
