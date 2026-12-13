import Foundation

/// Shared review diagnostics for the delivery manifest and PDF report. The
/// accepted snapshot is immutable; findings never silently change geometry.
enum ProjectFloorReview {
    static func messages(_ floor:ProjectLayoutRevision.Floor) -> [String] {
        var result:[String] = []
        for record in floor.elementDimensionOverrides ?? [] where !record.matchesCurrentGeometry(floor) {
            result.append(floor.name+": historical field-dimension association "+record.observationID.uuidString+"; target geometry requires review, original measurement evidence retained.")
        }
        if !floor.areas.boundaryComplete { result.append(floor.name+": floor boundary requires review; areas are provisional.") }
        if let separation = floor.floorSeparation,!separation.unassignedElementIDs.isEmpty {
            result.append(floor.name+": floor separation retained "+String(separation.unassignedElementIDs.count)+" unassigned elements in original capture "+separation.sourceCaptureID.uuidString+"; consult accepted JSON/source evidence before treating this floor as complete.")
        }
        for issue in PlanBoundaryReview.issues(floor.architecturalHouse) {
            let distance = issue.nearestWallDistance.isFinite ? String(format:"%.3f",locale:Locale(identifier:"en_US_POSIX"),issue.nearestWallDistance)+" m" : "unavailable"
            result.append(floor.name+": room "+issue.roomID.uuidString+" boundary edge "+String(issue.edgeIndex+1)+" has no nearby room-wall support (midpoint distance "+distance+"). Area is provisional; source contour retained.")
        }
        for issue in SharedOpeningReview.issues(floor.architecturalHouse) {
            result.append(floor.name+": shared openings "+issue.id+": "+issue.reason+"; observations retained for review")
        }
        for conflict in LayoutMeasurementResolution.lengthConflicts(floor) {
            result.append(floor.name+": wall "+conflict.measurement.wallID.uuidString+" geometry differs from locked field length by "+String(format:"%.3f",locale:Locale(identifier:"en_US_POSIX"),conflict.difference)+" m")
        }
        for issue in WallThicknessReview.issues(floor) {
            result.append(floor.name+": "+issue.id+" · "+WallThicknessReview.message(issue,locale:Locale(identifier:"en")))
        }
        for correction in floor.fieldPlacementCorrections ?? [] {
            result.append(floor.name+": field-constrained placement "+correction.id.uuidString+"; entered thickness "+String(format:"%.3f",locale:Locale(identifier:"en_US_POSIX"),correction.fieldThickness)+" m; independent registration not established by this correction; accuracy unknown; device validation pending.")
        }
        let confirmed = Set((floor.inclinedOpenings ?? []).filter(\.confirmed).map(\.id))
        let observedWindowIDs = Set((floor.observedRoofWindows ?? []).map(\.id)+(floor.inclinedOpenings ?? []).filter { !$0.confirmed }.map(\.id))
        for id in observedWindowIDs.sorted(by:{$0.uuidString < $1.uuidString}) where !confirmed.contains(id) { result.append(floor.name+": roof-window corners need confirmation "+id.uuidString) }
        if floor.elevation == nil { result.append(floor.name+": building elevation unknown; models retain a local floor datum") }
        for feature in floor.architecturalFeatures ?? [] where feature.kind == .unresolved { result.append(floor.name+": unresolved architectural feature "+feature.id.uuidString) }
        for feature in floor.architecturalFeatures ?? [] where feature.kind == .overheadBeam && ArchitecturalFeatureGeometry.beam(feature) == nil {
            result.append(floor.name+": beam "+feature.id.uuidString+" lacks a confirmed valid footprint or vertical extent; its 3D solid is omitted, original observations retained.")
        }
        return result
    }
    static func drawingNotice(_ floor:ProjectLayoutRevision.Floor,locale:Locale) -> String? {
        if !floor.areas.boundaryComplete { return AppLanguage.text("Provisional area · boundary needs review",locale:locale) }
        if !messages(floor).isEmpty { return AppLanguage.text("Unresolved survey items · see report",locale:locale) }
        return nil
    }
}
