import Foundation

enum LayoutMeasurementResolution {
    static func lockedWalls(_ floor:ProjectLayoutRevision.Floor) -> Set<UUID> {
        Set((floor.wallMeasurements ?? []).filter(\.locked).flatMap(\.wallIDs)+(floor.fieldWallLengths ?? []).filter(\.locked).map(\.wallID)+(floor.elementDimensionOverrides ?? []).filter {$0.locked && $0.quantity == .wallLength}.flatMap {$0.targets.compactMap(\.elementID)})
    }
    static func adjusting(_ floor:ProjectLayoutRevision.Floor) -> ProjectLayoutRevision.Floor {
        var result = floor
        result.house = PlanAdjustmentEngine.propose(floor.house,lockedWalls:lockedWalls(floor)).adjusted
        return result
    }
    /// Direct field entry must not bypass a previous measurement or lose its
    /// tolerance and source. Replacement requires the explicit removal flow.
    static func recordingLength(_ field: FieldWallLength, in floor: ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        try field.validate()
        guard LayoutWallInventory.items(floor.house).contains(where: { $0.id == field.wallID }) else {
            throw ProjectLayoutStore.Failure.invalid
        }
        let existing = floor.fieldWallLengths ?? []
        let typed = (floor.elementDimensionOverrides ?? []).filter { record in
            record.quantity == .wallLength && record.targets.contains { $0.elementID == field.wallID }
        }
        guard typed.allSatisfy({ abs($0.metres - field.metres) <= 1e-8 }) else { throw ProjectLayoutStore.Failure.stale }
        if let saved = existing.first(where: { $0.wallID == field.wallID && $0.locked }) {
            guard abs(saved.metres - field.metres) <= 1e-8 else { throw ProjectLayoutStore.Failure.stale }
            return floor
        }
        var result = floor
        result.fieldWallLengths = existing.filter { $0.wallID != field.wallID } + [field]
        return result
    }

    /// A competing measurement never replaces a locked field measurement.
    static func merging(_ proposed:SharedWallMeasurement,into floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        let existing = floor.wallMeasurements ?? []
        if existing.contains(where:{ $0.locked && !Set($0.wallIDs).isDisjoint(with:proposed.wallIDs) && $0.thickness != proposed.thickness }) { throw ProjectLayoutStore.Failure.stale }
        var result = floor
        if existing.contains(where:{ $0.locked && !Set($0.wallIDs).isDisjoint(with:proposed.wallIDs) }) { return floor }
        result.wallMeasurements = existing.filter { Set($0.wallIDs).isDisjoint(with:proposed.wallIDs) }+[proposed]
        return result
    }
}

struct FieldWallLength:Codable,Equatable,Identifiable {
    var id:UUID { wallID }
    var wallID:UUID
    var metres:Double
    var tolerance:Double = 0.01
    var locked = true
    func validate() throws {
        guard metres.isFinite,metres > 0,metres < 1000,tolerance.isFinite,(0.001...0.1).contains(tolerance) else { throw ProjectLayoutStore.Failure.invalid }
    }
}

extension LayoutMeasurementResolution {
    struct LengthConflict:Identifiable {
        var id:UUID { measurement.wallID }
        var measurement:FieldWallLength
        var geometryMetres:Double
        var difference:Double { abs(measurement.metres-geometryMetres) }
    }
    static func lengthConflicts(_ floor:ProjectLayoutRevision.Floor) -> [LengthConflict] {
        let walls = LayoutWallInventory.items(floor.house)
        return (floor.fieldWallLengths ?? []).compactMap { measurement in
            guard let wall = walls.first(where:{$0.id == measurement.wallID})?.wall,abs(wall.length-measurement.metres) > measurement.tolerance else { return nil }
            return .init(measurement:measurement,geometryMetres:wall.length)
        }
    }
}
