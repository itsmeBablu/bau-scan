import Foundation

/// Configurable measurement units (mm, meters, or both).
public enum MeasurementUnit: String, CaseIterable, Identifiable, Codable {
    case millimeters = "mm"
    case meters = "m"
    case both = "both"
    case feet = "ft"
    case inches = "in"
    case feetAndInches = "ft-in"

    public var id: String { rawValue }

    public var titleKey: String {
        switch self {
        case .millimeters: return "unit.millimeters"
        case .meters: return "unit.meters"
        case .both: return "unit.both"
        case .feet: return "Feet"
        case .inches: return "Inches"
        case .feetAndInches: return "Feet and inches"
        }
    }

    public var shortLabel: String {
        switch self {
        case .millimeters: return "mm"
        case .meters: return "m"
        case .both: return "mm & m"
        case .feet: return "ft"
        case .inches: return "in"
        case .feetAndInches: return "ft & in"
        }
    }
}

/// Measurements derived from a `FloorPlan`. All values in meters / m².
struct RoomMeasurements: Equatable {
    /// A visual wall width/preset is not a thickness measurement.
    static func supportedThickness(for wall:Wall) -> Double? {
        guard wall.thicknessProvenance == .estimatedFromBothRooms || wall.thicknessProvenance == .manuallyVerified,
              wall.thickness.isFinite,wall.thickness > 0,wall.thickness < 2 else { return nil }
        return wall.thickness
    }
    struct WallMeasure: Equatable, Identifiable {
        let id:UUID;let length:Double;let height:Double;let confidence:Confidence
        let thickness:Double?
        let thicknessSource:SharedWallMeasurement.Source
    }
    struct OpeningMeasure: Equatable, Identifiable {
        let id: UUID; let kind: Opening.Kind; let width: Double; let height: Double; let sillHeight: Double; let confidence: Confidence
    }
    struct ObjectMeasure: Equatable, Identifiable {
        let id: UUID; let category: String; let width: Double; let depth: Double; let height: Double; let confidence: Confidence
    }

    let floorArea: Double
    let perimeter: Double
    let ceilingHeight: ClosedRange<Double>
    let walls: [WallMeasure]
    let openings: [OpeningMeasure]
    let objects: [ObjectMeasure]

    init(plan: FloorPlan) {
        floorArea = Polygon2D.area(plan.floorPolygon)
        perimeter = plan.walls.reduce(0) { $0 + $1.length }
        ceilingHeight = plan.ceilingHeight
        walls = plan.walls.map { wall in
            let source = wall.thicknessProvenance ?? .assumed
            let valid = wall.thickness.isFinite && wall.thickness > 0
            return WallMeasure(id:wall.id,length:wall.length,height:wall.height,confidence:wall.confidence,
                               thickness:Self.supportedThickness(for:wall),thicknessSource:valid ? source : .unknown)
        }
        openings = plan.openings.map {
            OpeningMeasure(id: $0.id, kind: $0.kind, width: $0.width, height: $0.height, sillHeight: $0.sillHeight, confidence: $0.confidence)
        }
        objects = plan.objects.map {
            ObjectMeasure(id: $0.id, category: $0.category, width: $0.size.width, depth: $0.size.depth, height: $0.height, confidence: $0.confidence)
        }
    }

    var doors: [OpeningMeasure] { openings.filter { $0.kind == .door } }
    var windows: [OpeningMeasure] { openings.filter { $0.kind == .window } }
}

/// House measurements. The area is the **union** of rooms on the same story rather than
/// their sum, avoiding double-counting overlaps along shared walls.
struct HouseMeasurements: Equatable {
    let floorArea: Double
    let roomCount: Int
    let storyCount: Int

    init(house: House) {
        floorArea = house.stories.reduce(0) { $0 + Polygon2D.unionArea($1.rooms.map(\.floorPolygon)) }
        roomCount = house.allRooms.count
        storyCount = house.stories.count
    }
}

/// Measurement formatting for display and 2D exports: millimeters (mm)
/// and meters (m), m² to 1 decimal place, English dot-decimal standard.
enum MeasurementFormat {
    static var decimalPlaces: Int {
        let value = UserDefaults.standard.object(forKey:"measurementDecimalPlaces") as? Int ?? 2
        return min(3,max(1,value))
    }
    static func feet(_ meters:Double,locale:Locale = AppLanguage.locale) -> String {
        let f = NumberFormatter(); f.locale = locale
        f.minimumFractionDigits = decimalPlaces; f.maximumFractionDigits = decimalPlaces
        return (f.string(from:NSNumber(value:meters/0.3048)) ?? "—")+" ft"
    }

    static func inches(_ meters:Double,locale:Locale = AppLanguage.locale) -> String {
        let f = NumberFormatter(); f.locale = locale
        f.minimumFractionDigits = decimalPlaces; f.maximumFractionDigits = decimalPlaces
        return (f.string(from:NSNumber(value:meters/0.0254)) ?? "—")+" in"
    }
    static func feetAndInches(_ meters:Double,locale:Locale = AppLanguage.locale) -> String {
        guard meters.isFinite else { return "—" }
        let factor = pow(10.0,Double(decimalPlaces))
        // Round total inches before splitting so a rounded 12 inches carries to feet.
        let total = (abs(meters)/0.0254*factor).rounded()/factor
        let feet = floor(total/12), remainder = total-feet*12
        let f = NumberFormatter(); f.locale = locale; f.maximumFractionDigits = 0
        let sign = meters < 0 && total > 0 ? "−" : ""
        return sign+(f.string(from:NSNumber(value:feet)) ?? "—")+" ft "+inches(remainder*0.0254,locale:locale)
    }

    /// Formatted whole millimeters (e.g. "4,000 mm" or "4000 mm").
    static func millimeters(_ meters: Double, locale: Locale = AppLanguage.locale) -> String {
        let mm = (meters * 1000).rounded()
        let f = NumberFormatter(); f.locale = locale; f.maximumFractionDigits = 0
        return (f.string(from: mm as NSNumber) ?? "\(Int(mm))") + " mm"
    }

    /// Formatted meters with 2 decimal places using period separator (e.g. "4.00 m").
    static func meters(_ meters: Double, locale: Locale = AppLanguage.locale) -> String {
        let f = NumberFormatter(); f.locale = locale; f.minimumFractionDigits = decimalPlaces; f.maximumFractionDigits = decimalPlaces
        return (f.string(from: meters as NSNumber) ?? String(format: "%.2f", meters)) + " m"
    }

    /// Centimeters for backward compatibility (e.g. "400 cm").
    static func centimeters(_ meters: Double, locale: Locale = AppLanguage.locale) -> String {
        let cm = (meters * 100).rounded()
        let f = NumberFormatter(); f.locale = locale; f.maximumFractionDigits = 0
        return (f.string(from: cm as NSNumber) ?? "\(Int(cm))") + " cm"
    }

    /// Length formatting based on selected unit (mm, m, or both).
    static func length(_ metersValue: Double, unit: MeasurementUnit = .meters, locale: Locale = AppLanguage.locale) -> String {
        switch unit {
        case .feet: return feet(metersValue,locale:locale)
        case .inches: return inches(metersValue,locale:locale)
        case .feetAndInches: return feetAndInches(metersValue,locale:locale)
        case .millimeters:
            return millimeters(metersValue, locale: locale)
        case .meters:
            return meters(metersValue, locale: locale)
        case .both:
            return "\(millimeters(metersValue, locale: locale)) (\(meters(metersValue, locale: locale)))"
        }
    }

    /// Floor area in m² with 1 decimal place (e.g. "12.0 m²").
    static func squareMeters(_ m2: Double, locale: Locale = AppLanguage.locale) -> String {
        let f = NumberFormatter(); f.locale = locale; f.minimumFractionDigits = 1; f.maximumFractionDigits = 1
        return (f.string(from: m2 as NSNumber) ?? String(format: "%.1f", m2)) + " m²"
    }

    /// Opening width (top label on dimension line).
    static func openingWidth(_ width: Double, unit: MeasurementUnit = .meters, locale: Locale = AppLanguage.locale) -> String {
        switch unit {
        case .feet: return feet(width,locale:locale)
        case .inches: return inches(width,locale:locale)
        case .feetAndInches: return feetAndInches(width,locale:locale)
        case .millimeters:
            return millimeters(width, locale: locale)
        case .meters:
            return meters(width, locale: locale)
        case .both:
            let mm = Int((width * 1000).rounded())
            let m = String(format: "%.*f", locale: locale, decimalPlaces,width)
            return "\(mm) mm (\(m) m)"
        }
    }

    /// Opening height (bottom label under dimension line).
    static func openingHeight(_ height: Double, unit: MeasurementUnit = .meters, locale: Locale = AppLanguage.locale) -> String {
        switch unit {
        case .feet: return feet(height,locale:locale)
        case .inches: return inches(height,locale:locale)
        case .feetAndInches: return feetAndInches(height,locale:locale)
        case .millimeters:
            return millimeters(height, locale: locale)
        case .meters:
            return meters(height, locale: locale)
        case .both:
            let mm = Int((height * 1000).rounded())
            let m = String(format: "%.*f", locale: locale, decimalPlaces,height)
            return "\(mm) mm (\(m) m)"
        }
    }

    /// Combined opening dimensions (W / H).
    static func openingDimensions(width: Double, height: Double, unit: MeasurementUnit = .meters, locale: Locale = AppLanguage.locale) -> String {
        "W: \(openingWidth(width, unit: unit, locale: locale)) · H: \(openingHeight(height, unit: unit, locale: locale))"
    }

    /// Parapet / sill height (BRH: Brüstungshöhe / Parapet Height) for windows.
    static func parapetHeight(_ sillHeight: Double, unit: MeasurementUnit = .meters, locale: Locale = AppLanguage.locale) -> String {
        switch unit {
        case .feet: return "BRH: \(feet(sillHeight,locale:locale))"
        case .inches: return "BRH: \(inches(sillHeight,locale:locale))"
        case .feetAndInches: return "BRH: \(feetAndInches(sillHeight,locale:locale))"
        case .millimeters:
            return "BRH: \(millimeters(sillHeight, locale: locale))"
        case .meters:
            return "BRH: \(meters(sillHeight, locale: locale))"
        case .both:
            let mm = Int((sillHeight * 1000).rounded())
            let m = String(format: "%.*f", locale: locale, decimalPlaces,sillHeight)
            return "BRH: \(mm) mm (\(m) m)"
        }
    }
}
