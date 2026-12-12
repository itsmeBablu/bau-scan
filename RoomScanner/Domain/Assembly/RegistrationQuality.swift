import Foundation

/// Derived diagnostics only: residuals compare correspondences, not the survey
/// to physical truth. No new fields are written into native or layout packages.
enum RegistrationQuality {
    struct Settings {
        var warningResidual = 0.05
        var thicknessResidualLimit = 0.03
        var rejectionResidual = 0.10
        var minimumIndependentBaseline = 0.20
    }
    enum Evidence:String { case weak, redundant, inconsistent }
    struct Report:Equatable {
        var count:Int
        var rms:Double
        var maximum:Double
        var evidence:Evidence
        var residualWarning:Bool
        var eligibleForThickness:Bool
    }
    static func report(matches:[RoomFeatureAlignment.Match],transform:Transform2D,settings:Settings = .init()) -> Report? {
        guard (2...1000).contains(matches.count),
              [settings.warningResidual,settings.thicknessResidualLimit,settings.rejectionResidual,settings.minimumIndependentBaseline].allSatisfy({ $0.isFinite && $0 > 0 }),
              transform.translation.x.isFinite,transform.translation.y.isFinite,transform.rotation.isFinite,
              matches.allSatisfy({ [$0.local.x,$0.local.y,$0.floor.x,$0.floor.y].allSatisfy(\.isFinite) }) else { return nil }
        // Repeated taps on the same pair are one correspondence, not additional
        // independent support. A source/target reused for a different counterpart
        // is ambiguous and must not qualify a thickness registration.
        var sourceToTarget:[Point2D:Point2D] = [:],targetToSource:[Point2D:Point2D] = [:]
        var unique:[RoomFeatureAlignment.Match] = []
        for match in matches {
            if let target = sourceToTarget[match.local] {
                guard target == match.floor else { return nil }
                continue
            }
            if let source = targetToSource[match.floor],source != match.local { return nil }
            sourceToTarget[match.local] = match.floor;targetToSource[match.floor] = match.local;unique.append(match)
        }
        guard unique.count >= 2 else { return nil }
        let residuals = unique.map { transform.apply($0.local).distance(to:$0.floor) }
        let maximum = residuals.max() ?? .infinity
        // Use the longest baseline, not whichever two points happened to be
        // entered first. Both local and target features must span a plane.
        func spread(_ points:[Point2D]) -> Bool {
            var pair:(Point2D,Point2D)?,longest = 0.0
            for i in points.indices { for j in points.indices where j > i {
                let length = points[i].distance(to:points[j])
                if length > longest { longest = length;pair = (points[i],points[j]) }
            } }
            guard let (a,b) = pair,longest >= settings.minimumIndependentBaseline else { return false }
            let d = (b-a).normalized
            return points.contains { p in let delta = p-a;return abs(delta.x*d.y-delta.y*d.x) >= settings.minimumIndependentBaseline }
        }
        let redundant = unique.count >= 3 && spread(unique.map(\.local)) && spread(unique.map(\.floor))
        let evidence:Evidence = maximum > settings.rejectionResidual+1e-10 ? .inconsistent : redundant ? .redundant : .weak
        return .init(count:unique.count,rms:sqrt(residuals.reduce(0){$0+$1*$1}/Double(residuals.count)),maximum:maximum,evidence:evidence,
                     residualWarning:maximum > settings.warningResidual+1e-10,eligibleForThickness:redundant && maximum <= settings.thicknessResidualLimit+1e-10)
    }
    struct RoomReport:Identifiable {
        var id:UUID
        var name:String
        var registration:Report?
        var jointResiduals:[Double]
    }
    static func rooms(_ floor:ProjectLayoutRevision.Floor) -> [RoomReport] {
        floor.observationHouse.allRooms.sorted { $0.id.uuidString < $1.id.uuidString }.map { room in
            let records = (floor.roomRegistrations ?? []).filter { $0.roomIDs.contains(room.id) || $0.roomIDs.contains(room.sourceCaptureID ?? room.id) }
            let fit = records.count == 1 ? records.first.flatMap { report(matches:$0.matches,transform:$0.transform) } : nil
            // A joint correction makes the old source registration historical;
            // report current residuals against the retained joint constraints.
            var residuals:[Double] = []
            if let joint = floor.jointPlacement {
                let keys = Set(["room:"+room.id.uuidString]+records.map { $0.source.id })
                for constraint in joint.constraints where keys.contains(constraint.first) || keys.contains(constraint.second) {
                    if let first = joint.corrections[constraint.first],let second = joint.corrections[constraint.second] {
                        residuals += constraint.pairs.map { first.apply($0.first).distance(to:second.apply($0.second)) }
                    }
                }
            }
            return .init(id:room.id,name:room.name,registration:floor.jointPlacement == nil ? fit : nil,jointResiduals:residuals)
        }
    }
    static func lines(_ floor:ProjectLayoutRevision.Floor,locale:Locale) -> [String] {
        func cm(_ value:Double) -> String { value.formatted(.number.locale(locale).precision(.fractionLength(2)))+" cm" }
        let reports = rooms(floor)
        var lines = reports.map { room in
            let prefix = room.name+" ["+room.id.uuidString+"]: "
            if !room.jointResiduals.isEmpty {
                let maximum = room.jointResiduals.max() ?? 0
                let rms = sqrt(room.jointResiduals.reduce(0){$0+$1*$1}/Double(room.jointResiduals.count))
                return prefix+AppLanguage.text("Joint feature residuals",locale:locale)+" · RMS "+cm(rms*100)+" · max "+cm(maximum*100)+" · "+String(room.jointResiduals.count)+" "+AppLanguage.text("point pairs",locale:locale)
            }
            guard let quality = room.registration else { return prefix+AppLanguage.text("Independent registration not established",locale:locale) }
            return prefix+summary(quality,locale:locale)
        }
        let maxima = reports.compactMap { room -> Double? in
            if let maximum = room.jointResiduals.max() { return maximum }
            return room.registration?.maximum
        }
        if let worst = maxima.max() {
            lines.insert(AppLanguage.text("Worst available room residual",locale:locale)+": "+cm(worst*100)+" · "+String(maxima.count)+"/"+String(reports.count)+" · "+AppLanguage.text("Residuals are not physical accuracy",locale:locale),at:0)
        }
        return lines
    }
    struct LengthCheck:Equatable {
        var roomID:UUID
        var wallID:UUID
        var observed:Double
        var reference:Double
        var signedDifference:Double { observed-reference }
        var relativeDifference:Double { signedDifference/reference }
    }
    static func lengthChecks(_ floor:ProjectLayoutRevision.Floor) -> [LengthCheck] {
        let fields = floor.fieldWallLengths ?? []
        return floor.observationHouse.allRooms.sorted { $0.id.uuidString < $1.id.uuidString }.flatMap { room in
            fields.sorted { $0.wallID.uuidString < $1.wallID.uuidString }.compactMap { field -> LengthCheck? in
                guard (try? field.validate()) != nil,let wall = room.walls.first(where:{$0.id == field.wallID}),wall.length.isFinite else { return nil }
                return LengthCheck(roomID:room.id,wallID:wall.id,observed:wall.length,reference:field.metres)
            }
        }
    }
    static func lengthLines(_ floor:ProjectLayoutRevision.Floor,locale:Locale) -> [String] {
        lengthChecks(floor).map { check in
            let room = floor.observationHouse.allRooms.first { $0.id == check.roomID }
            let delta = (check.signedDifference*100).formatted(.number.locale(locale).precision(.fractionLength(2)))+" cm"
            let ratio = (check.relativeDifference*100).formatted(.number.locale(locale).precision(.fractionLength(2)))+"%"
            return (room?.name ?? check.roomID.uuidString)+" ["+check.roomID.uuidString+"] · "+check.wallID.uuidString+" · "+AppLanguage.text("Entered reference length comparison",locale:locale)+": "+delta+" ("+ratio+") · "+AppLanguage.text("No scale correction applied",locale:locale)
        }
    }
    static func summary(_ quality:Report,locale:Locale) -> String {
        func cm(_ value:Double) -> String { (value*100).formatted(.number.locale(locale).precision(.fractionLength(2)))+" cm" }
        let status = quality.evidence == .weak ? "Weak evidence: cannot detect inconsistency reliably" : quality.evidence == .inconsistent ? "Inconsistent matching features" : "Redundant matching features"
        return "RMS "+cm(quality.rms)+" · max "+cm(quality.maximum)+" · "+String(quality.count)+" "+AppLanguage.text("point pairs",locale:locale)+" · "+AppLanguage.text(status,locale:locale)+(quality.residualWarning ? " · "+AppLanguage.text("Residual exceeds 5 cm; review matches",locale:locale) : "")
    }
}
