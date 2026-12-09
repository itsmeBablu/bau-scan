import SwiftUI

struct JointRoomPlacementView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var groups:[JointRoomPlacement.Group] = []
    @State private var first = "",second = "",anchor = ""
    @State private var a:[Point2D] = [],b:[Point2D] = []
    @State private var constraints:[JointRoomPlacement.Constraint] = []
    @State private var proposal:ProjectLayoutRevision.Floor?
    @State private var baseline:ProjectLayoutRevision.Floor?
    @State private var error:String?
    @State private var worker:Task<Void,Never>?
    @State private var busy = false
    var body:some View {
        ScrollView {
            VStack(spacing:DS.Spacing.l) {
                Text("Match observed corners or doorway jambs. Independent scans move as groups; rooms within one continuous house scan can align individually. No scaling is applied.").font(.callout)
                Picker("Fixed source",selection:$anchor) { ForEach(groups) { Text($0.house.name).tag($0.id) } }
                Picker("First source",selection:$first) { ForEach(groups) { Text($0.house.name).tag($0.id) } }.onChange(of:first) { _,_ in a = [] }
                if let group = groups.first(where:{$0.id == first}) { FeatureSelectionPlan(house:group.house,selected:$a).frame(height:250) }
                Picker("Second source",selection:$second) { ForEach(groups) { Text($0.house.name).tag($0.id) } }.onChange(of:second) { _,_ in b = [] }
                if let group = groups.first(where:{$0.id == second}) { FeatureSelectionPlan(house:group.house,selected:$b).frame(height:250) }
                Button("Add confirmed matching pair") {
                    constraints.append(.init(first:first,second:second,pairs:zip(a,b).map { .init(first:$0.0,second:$0.1) }))
                    a = [];b = [];proposal = nil
                }.disabled(first == second || a.count < 2 || a.count != b.count)
                Text("\(constraints.count) source connections").font(.caption)
                Button("Preview joint placement") { worker = Task { await preview() } }.disabled(constraints.isEmpty || busy)
                if busy { ProgressView() }
                if let proposal {
                    AdjustablePlanPreview(house:proposal.architecturalHouse).frame(height:380)
                    Button("Apply joint placement to draft") {
                        guard baseline == floor else { self.error = "The draft changed. Reopen joint placement.";return }
                        floor = proposal;self.proposal = nil;constraints = []
                    }
                }
                Button("Clear connections") { constraints = [];a = [];b = [];proposal = nil }
                if let error { Text(error).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
            }.padding().disabled(busy)
        }.navigationTitle("Joint source placement")
            .task {
                do { groups = try JointRoomPlacement.groups(floor);first = groups.first?.id ?? "";second = groups.dropFirst().first?.id ?? "";anchor = first;baseline = floor }
                catch { self.error = "Source ownership is ambiguous. Use individual feature matching first." }
            }
            .onDisappear { worker?.cancel();worker = nil }
    }
    private func preview() async {
        guard !busy,baseline == floor else { return }
        busy = true;defer { busy = false }
        let snapshot = floor,groups = groups,constraints = constraints,anchor = anchor
        do {
            let result = try await BackgroundWork.run {
                let record = try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:anchor)
                return try JointRoomPlacement.applying(record,to:snapshot)
            }
            guard !Task.isCancelled,floor == snapshot else { return }
            proposal = result;error = nil
        } catch { if !Task.isCancelled { self.error = "Placement is ambiguous, disconnected or inconsistent. Check all matching features.";proposal = nil } }
    }
}
