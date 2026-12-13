import Foundation

/// Presentation milestone requested by the user. Loop completion is NOT room
/// coverage, dimensional accuracy or an accepted geometry revision.
struct RoomLoopProgress {
    private var start:TechnicalPoint3?
    private var previous:TechnicalPoint3?
    private var startHeading:Double = 0
    private var previousHeading:Double = 0
    private var turn:Double = 0
    private var distance:Double = 0
    private var twiceArea:Double = 0
    private var departed = false
    private(set) var completed = false
    mutating func reset() { self = .init() }
    mutating func observe(position:TechnicalPoint3,heading:Double,trackingStable:Bool,hasRoomGeometry:Bool) {
        guard trackingStable,hasRoomGeometry,[position.x,position.y,position.z,heading].allSatisfy(\.isFinite) else { reset();return }
        guard !completed else { return }
        guard let start,let previous else {
            self.start = position;self.previous = position;startHeading = heading;previousHeading = heading;return
        }
        func separation(_ a:TechnicalPoint3,_ b:TechnicalPoint3) -> Double { hypot(a.x-b.x,a.z-b.z) }
        let step = separation(position,previous)
        let delta = atan2(sin(heading-previousHeading),cos(heading-previousHeading))
        // Tracking jumps are not a walked or viewed loop.
        guard step <= 1,abs(delta) <= .pi/2 else { reset();return }
        turn += delta;previousHeading = heading
        if step >= 0.02 {
            distance += step
            twiceArea += (previous.x-start.x)*(position.z-start.z)-(position.x-start.x)*(previous.z-start.z)
            self.previous = position
        }
        let fromStart = separation(position,start)
        departed = departed || fromStart >= 0.75
        let walked = departed && distance >= 2.5 && fromStart <= 0.4 && abs(twiceArea)/2 >= 0.25
        let headingReturn = abs(atan2(sin(heading-startHeading),cos(heading-startHeading)))
        let viewed = abs(turn) >= 2 * .pi-0.15 && headingReturn <= 0.35
        completed = walked || viewed
    }
}
