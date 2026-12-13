import Foundation

/// Entered values only. No saved scan value is promoted into field evidence.
enum ElementMeasurementEntry {
    static func metres(_ text:String,inches:String = "",unit:MeasurementUnit,locale:Locale) -> Double? {
        func parse(_ text:String) -> Double? {
            let value = text.trimmingCharacters(in:.whitespacesAndNewlines)
            let separator = NSRegularExpression.escapedPattern(for:locale.decimalSeparator ?? ".")
            let pattern = "^(?:\\p{Nd}+(?:"+separator+"\\p{Nd}*)?|"+separator+"\\p{Nd}+)$"
            guard !value.isEmpty,value.count <= 100,value.range(of:pattern,options:.regularExpression) != nil,
                  let result = try? Double(value,format:.number.locale(locale),lenient:false),result.isFinite,result >= 0 else { return nil }
            return result
        }
        let result:Double
        if unit == .feetAndInches {
            guard !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || !inches.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                  let feet = text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? 0 : parse(text),
                  let inch = inches.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? 0 : parse(inches),feet.rounded() == feet,inch < 12 else { return nil }
            result = feet*0.3048+inch*0.0254
        } else {
            guard let value = parse(text) else { return nil }
            switch unit { case .millimeters:result = value/1000;case .feet:result = value*0.3048;case .inches:result = value*0.0254;default:result = value }
        }
        return result.isFinite && result < 100_000 ? result : nil
    }
    static func make(document:ElementMeasurement.Document,floor:ProjectLayoutRevision.Floor,roomID:UUID,elementID:UUID?,quantity:ElementMeasurement.Quantity,source:ElementMeasurement.Source,values:[Double]) throws -> (ElementReview.Snapshot,ElementMeasurement.Observation) {
        try document.validate()
        guard source != .tap,(1...20).contains(values.count),values.allSatisfy({$0.isFinite && $0 >= 0 && $0 < 100_000}),
              floor.observationHouse.allRooms.filter({$0.id == roomID}).count == 1,
              let room = floor.observationHouse.allRooms.first(where:{$0.id == roomID}) else { throw ElementMeasurement.Failure.invalid }
        let snapshot = document.snapshots.first(where:{$0.floorID == floor.id && $0.room == room}) ?? .init(id:UUID(),floorID:floor.id,room:room)
        let sorted = values.sorted(),middle = sorted.count/2
        let median = sorted.count%2 == 0 ? (sorted[middle-1]+sorted[middle])/2 : sorted[middle]
        let observation = ElementMeasurement.Observation(snapshotID:snapshot.id,roomID:roomID,elementID:elementID,sources:floor.sources,quantity:quantity,metres:median,source:source,method:source.method,repeats:values.map {.init(metres:$0,source:source,method:source.method)})
        var next = document
        if !next.snapshots.contains(where:{$0.id == snapshot.id}) { next.snapshots.append(snapshot) }
        next.observations.append(observation);try next.validate()
        return (snapshot,observation)
    }
}
