import SwiftUI

struct SharedOpeningReviewView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var proposal:SharedOpeningCorrection.Proposal?
    @State private var error:String?
    private var issues:[SharedOpeningReview.Issue] { SharedOpeningReview.issues(floor.architecturalHouse) }
    var body:some View {
        List {
            Section {
                Text("Choose the observation confirmed on site. Dimensions are copied to both room-side hosts; no values are averaged. Original scan packages remain unchanged.").font(.caption)
                ForEach(issues) { issue in
                    VStack(alignment:.leading,spacing:DS.Spacing.s) {
                        Text(issue.reason).font(.caption)
                        ForEach([issue.first,issue.second],id:\.self) { id in
                            if let room = floor.observationHouse.allRooms.first(where:{$0.openings.contains(where:{$0.id == id})}),let opening = room.openings.first(where:{$0.id == id}) {
                                Text(room.name+" · "+String(id.uuidString.prefix(8)))
                                Text("Width: \(opening.width,format:.number.precision(.fractionLength(3))) m · height: \(opening.height,format:.number.precision(.fractionLength(3))) m").font(.caption)
                                Button("Preview using this observation") {
                                    do { proposal = try SharedOpeningCorrection.propose(floor,first:issue.first,second:issue.second,chosen:id);error = nil }
                                    catch { self.error = "The selected opening does not fit both observed host walls. Confirm the geometry before applying.";proposal = nil }
                                }
                            }
                        }
                    }
                }
                if issues.isEmpty { Text("No shared-opening conflicts found in supported geometry.").font(.caption) }
            }
            if let proposal {
                Section("Preview") {
                    AdjustablePlanPreview(house:proposal.adjusted.architecturalHouse).frame(height:350)
                    Button("Apply shared-opening correction to draft") {
                        guard floor == proposal.original else { error = "The draft changed. Preview the correction again.";self.proposal = nil;return }
                        floor = proposal.adjusted;self.proposal = nil
                    }
                }
            }
            if let error { Text(error).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
        }.navigationTitle("Shared openings")
    }
}
