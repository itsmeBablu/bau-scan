import SwiftUI

struct PlanBoundaryReviewView:View {
    let house:House
    private var issues:[PlanBoundaryReview.Issue] { PlanBoundaryReview.issues(house) }
    var body:some View {
        List {
            Section {
                Text("These derived boundary edges lack nearby walls in their room observation. This is a topology warning, not a measurement of sensor accuracy. Original contours and dimensions are retained.").font(.caption)
                Plan2DView(house:house).frame(height:350)
            }
            ForEach(issues) { issue in
                VStack(alignment:.leading) {
                    Text(house.allRooms.first(where:{$0.id == issue.roomID})?.name ?? "Room")
                    Text("Boundary edge \(issue.edgeIndex+1)").font(.caption)
                    if issue.nearestWallDistance.isFinite { Text("Nearest wall at edge midpoint: \(issue.nearestWallDistance,format:.number.precision(.fractionLength(3))) m").font(.caption) }
                }
            }
            if issues.isEmpty { Text("No unsupported wall-derived boundary edges found by this screening check.").font(.caption) }
        }.navigationTitle("Boundary support")
    }
}
