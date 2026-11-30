import Foundation

/// Smart-Bau's equipmentPlanStrokes conventions, mapped from local X/Z to plan X/-Z.
/// The enclosing footprint always uses the scan's measured width, depth and rotation.
struct PlanFurnitureSymbol {
    let footprint: [Point2D]
    let detail: [Segment2D]

    init(_ object: PlacedObject) {
        let transform = Transform2D(translation: object.center, rotation: object.angle)
        func point(_ x: Double, _ z: Double) -> Point2D {
            transform.apply(.init(x: x * object.size.width, y: -z * object.size.depth))
        }
        func line(_ x: Double, _ z: Double, _ endX: Double, _ endZ: Double) -> Segment2D {
            .init(start: point(x,z), end: point(endX,endZ))
        }
        func rectangle(_ x:Double,_ z:Double,_ width:Double,_ depth:Double) -> [Segment2D] {
            [line(x,z,x+width,z),line(x+width,z,x+width,z+depth),line(x+width,z+depth,x,z+depth),line(x,z+depth,x,z)]
        }
        func ellipse(_ x:Double,_ z:Double,_ width:Double,_ depth:Double) -> [Segment2D] {
            (0..<32).map { index in
                let a = Double(index)*2*Double.pi/32,b = Double(index+1)*2*Double.pi/32
                return line(x+cos(a)*width/2,z+sin(a)*depth/2,x+cos(b)*width/2,z+sin(b)*depth/2)
            }
        }
        footprint = [point(-0.5,-0.5), point(0.5,-0.5), point(0.5,0.5), point(-0.5,0.5)]
        switch object.category.lowercased() {
        case "car":
            detail = rectangle(-0.42,-0.24,0.84,0.48)+[line(-0.42,-0.24,0.42,0.24),line(0.42,-0.24,-0.42,0.24)]
        case "plant":
            detail = ellipse(0,0,0.9,0.9)+ellipse(0,0,0.3,0.3)
        case "stairs":
            detail = (1..<12).map { line(-0.48,-0.5+Double($0)/12,0.48,-0.5+Double($0)/12) }
        case "chair", "dining-chair":
            detail = [line(-0.5,-0.3,0.5,-0.3)]
        case "sofa", "sofa-2", "sofa-3", "armchair":
            var strokes = [line(-0.37,0.5,-0.37,-0.26), line(-0.37,-0.26,0.37,-0.26), line(0.37,-0.26,0.37,0.5)]
            let family = object.category.lowercased()
            let seats: Int
            switch family {
            case "armchair": seats = 1
            case "sofa-2": seats = 2
            case "sofa-3": seats = 3
            default: seats = object.size.width > 2 ? 3 : 2
            }
            for i in 1..<seats {
                let x = 0.74 * Double(i) / Double(seats) - 0.37
                strokes.append(line(x,-0.26,x,0.5))
            }
            detail = strokes
        case "bed", "double-bed", "single-bed":
            var strokes = rectangle(-0.46,-0.46,0.92,0.92)
            strokes += [line(-0.46,-0.12,0.46,-0.12),line(-0.46,-0.08,0.46,-0.08)]
            if object.size.width > 1.2 {
                strokes += rectangle(-0.40,-0.40,0.35,0.22)+rectangle(0.05,-0.40,0.35,0.22)
            } else { strokes += rectangle(-0.35,-0.40,0.70,0.22) }
            detail = strokes
        case "sink":
            detail = rectangle(-0.40,-0.36,0.80,0.72)+ellipse(0,0,0.55,0.52)+ellipse(0,0,0.07,0.07)+[line(0,-0.45,0,-0.15)]
        case "bathtub", "bath":
            detail = rectangle(-0.40,-0.44,0.80,0.88)+ellipse(0,-0.30,0.10,0.06)+[line(0,-0.49,0,-0.25)]
        case "toilet":
            detail = rectangle(-0.40,-0.46,0.80,0.24)+ellipse(0,0.12,0.72,0.65)+ellipse(0,0.12,0.48,0.44)
        case "stove", "oven", "cooktop":
            detail = ellipse(-0.23,-0.22,0.28,0.28)+ellipse(0.23,-0.22,0.28,0.28)+ellipse(-0.23,0.22,0.28,0.28)+ellipse(0.23,0.22,0.28,0.28)
        case "washer", "dryer", "washerdryer", "washer / dryer", "washer_dryer":
            detail = ellipse(0,0.05,0.70,0.68)+[line(-0.5,-0.35,0.5,-0.35)]+ellipse(0.30,-0.42,0.07,0.07)
        case "television", "tv":
            detail = rectangle(-0.45,-0.40,0.90,0.70)+[line(-0.18,0.43,0.18,0.43),line(0,0.3,0,0.43)]
        default:
            detail = []
        }
    }
}
