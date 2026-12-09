import SwiftUI

struct ProjectFloorAdjustmentView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @Environment(\.dismiss) private var dismiss
    @State private var adjusted = true
    @State private var separateRooms = false
    @State private var joinBeamRegions = false
    private var proposal:PlanAdjustmentEngine.Proposal { PlanAdjustmentEngine.propose(floor.observationHouse,lockedWalls:LayoutMeasurementResolution.lockedWalls(floor),rebuildUnsupportedContours:true) }
    private var candidate:ProjectLayoutRevision.Floor {
        var result = floor
        result.house = separateRooms ? AdjustedRoomBoundaries.splitSupportedRooms(proposal.adjusted) : proposal.adjusted
        let alternatives = Set(floor.alternativeRoomIDs ?? [])
        for i in result.house.stories.indices {
            let index = result.house.stories[i].index
            let retained = floor.house.stories.first(where:{$0.index == index})?.rooms.filter { alternatives.contains($0.id) } ?? []
            result.house.stories[i].rooms += retained
        }
        return joinBeamRegions ? BeamRegionJoin.propose(result) : result
    }
    var body:some View {
        GeometryReader { geometry in
            VStack(spacing:DS.Spacing.s) {
                Picker("Preview",selection:$adjusted) { Text("Original").tag(false);Text("Adjusted").tag(true) }.pickerStyle(.segmented).padding(.horizontal)
                AdjustablePlanPreview(house:adjusted ? candidate.architecturalHouse : floor.architecturalHouse,highlightedWallIDs:adjusted ? Set(proposal.changes.map(\.wallID)) : [],architecturalFeatures:floor.architecturalFeatures ?? [],roofWindows:floor.inclinedOpenings ?? [],persistenceKey:floor.id.uuidString)
                    .frame(height:max(160,geometry.size.height*0.60)).layoutPriority(1)
                ScrollView {
                    VStack(alignment:.leading,spacing:DS.Spacing.m) {
                        if adjusted && !proposal.changes.isEmpty { Text("Orange walls have proposed endpoint repairs.").font(.caption).foregroundStyle(.secondary) }
                        Toggle("Separate rooms at supported walls",isOn:$separateRooms)
                        Toggle("Join regions beneath confirmed beams",isOn:$joinBeamRegions)
                        Text("Locked wall measurements are preserved. Apply updates this draft; Accept project layout saves the revision and Undo history.").font(.caption)
                        Text("\(proposal.changes.count) proposed wall repairs").font(.caption)
                        if !proposal.boundaryRoomIDs.isEmpty {
                            Text("Unsupported room contours rebuilt from unique closed observed wall loops. Review the changed boundaries and areas before Apply.").font(.caption)
                            Text(proposal.boundaryRoomIDs.map { String($0.uuidString.prefix(8)) }.joined(separator:" · ")).font(.caption)
                        }
                        if !SharedOpeningReview.issues(candidate.architecturalHouse).isEmpty {
                            Text("Shared opening observations conflict. Original sizes and positions are retained for review.").font(.caption).foregroundStyle(DS.ColorToken.warning.color)
                        }
                        if !candidate.areas.boundaryComplete {
                            Text("Floor boundary needs review · area is provisional").font(.caption).foregroundStyle(DS.ColorToken.warning.color)
                            NavigationLink("Review boundary support") { PlanBoundaryReviewView(house:candidate.architecturalHouse) }
                        }
                    }.padding()
                }.frame(maxHeight:.infinity)
            }
        }.navigationTitle("Adjust Plan")
            .toolbar { ToolbarItem(placement:.confirmationAction) {
                Button("Apply to floor draft") { floor = candidate;dismiss() }.disabled(candidate == floor)
            } }
    }
}
