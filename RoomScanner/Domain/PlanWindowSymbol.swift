import Foundation

/// Drawing geometry only, in metres. Not a measured frame specification.
/// A clear wall opening, slim frame, double glazing and solid end jambs.
struct PlanWindowSymbol {
    let frame:[Point2D]
    let jambs:[[Point2D]]
    let glazing:[Segment2D]
    init(segment:Segment2D,wallThickness:Double) {
        let half = min(max(wallThickness,0.01)*0.28,0.06)
        let jamb = min(0.035,segment.length*0.08)
        let n = segment.leftNormal, d = segment.direction
        func rectangle(_ a:Point2D,_ b:Point2D) -> [Point2D] {
            [a+n*half,b+n*half,b-n*half,a-n*half]
        }
        frame = rectangle(segment.start,segment.end)
        jambs = [rectangle(segment.start,segment.start+d*jamb),rectangle(segment.end-d*jamb,segment.end)]
        let a = segment.start+d*jamb,b = segment.end-d*jamb,glass = half*0.22
        glazing = [Segment2D(start:a+n*glass,end:b+n*glass),Segment2D(start:a-n*glass,end:b-n*glass)]
    }
}
