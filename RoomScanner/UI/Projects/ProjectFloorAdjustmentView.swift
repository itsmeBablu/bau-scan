import SwiftUI

struct ProjectFloorAdjustmentView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @Environment(\.dismiss) private var dismiss
    @State private var adjusted = true
    @State private var separateRooms = false
    private var proposal:PlanAdjustmentEngine.Proposal { PlanAdjustmentEngine.propose(floor.observationHouse,lockedWalls:LayoutMeasurementResolution.lockedWalls(floor)) }
    private var candidate:ProjectLayoutRevision.Floor {
        var result = floor
        result.house = separateRooms ? AdjustedRoomBoundaries.splitSupportedRooms(proposal.adjusted) : proposal.adjusted
        let alternatives = Set(floor.alternativeRoomIDs ?? [])
        for i in result.house.stories.indices {
            let index = result.house.stories[i].index
            let retained = floor.house.stories.first(where:{$0.index == index})?.rooms.filter { alternatives.contains($0.id) } ?? []
            result.house.stories[i].rooms += retained
        }
        return result
    }
    var body:some View {
        VStack {
            Picker("Preview",selection:$adjusted) { Text("Original").tag(false);Text("Adjusted").tag(true) }.pickerStyle(.segmented).padding()
            AdjustablePlanPreview(house:adjusted ? candidate.architecturalHouse : floor.architecturalHouse,highlightedWallIDs:adjusted ? Set(proposal.changes.map(\.wallID)) : []).frame(minHeight:300,maxHeight:.infinity).layoutPriority(1)
                if adjusted && !proposal.changes.isEmpty { Text("Orange walls have proposed endpoint repairs.").font(.caption).foregroundStyle(.secondary) }
            Toggle("Separate rooms at supported walls",isOn:$separateRooms).padding(.horizontal)
            Text("Locked wall measurements are preserved. Apply updates this draft; Accept project layout saves the revision and Undo history.").font(.caption).padding()
            Text("\(proposal.changes.count) proposed wall repairs").font(.caption)
            Button("Apply to floor draft") { floor = candidate;dismiss() }.disabled(candidate == floor).padding()
        }.navigationTitle("Adjust Plan")
    }
}
