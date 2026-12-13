import SwiftUI

struct JointRoomPlacementView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @State private var groups:[JointRoomPlacement.Group] = []
    @State private var first = ""
    @State private var second = ""
    @State private var anchor = ""
    @State private var a:[Point2D] = []
    @State private var b:[Point2D] = []
    @State private var constraints:[JointRoomPlacement.Constraint] = []
    @State private var discovery:JointRoomPlacement.ConnectionDiscovery?
    @State private var proposal:ProjectLayoutRevision.Floor?
    @State private var baseline:ProjectLayoutRevision.Floor?
    @State private var error:String?
    @State private var worker:Task<Void,Never>?
    @State private var busy = false
    @State private var active = true
    @State private var invalidated = false
    @State private var applied = false
    @State private var unchanged = false
    @State private var generation = UUID()
    private var isCurrent:Bool { !invalidated && !applied && baseline == floor }
    private var pair:(JointRoomPlacement.Group,JointRoomPlacement.Group)? {
        guard first != second,let a = groups.first(where:{$0.id == first}),let b = groups.first(where:{$0.id == second}) else { return nil }
        return (a,b)
    }
    var body:some View {
        ScrollView {
            VStack(spacing:DS.Spacing.l) {
                Text("Match observed corners or doorway jambs. Independent scans move as groups; rooms within one continuous house scan can align individually. No scaling is applied.").font(.callout)
                if applied { Text("Placement applied to draft. Return to the floor editor to accept it.").font(.callout) }
                if groups.count < 2 { Text("At least two sources are needed for joint placement.").font(.caption) }
                Picker("Fixed source",selection:$anchor) { ForEach(groups) { Text($0.house.name).tag($0.id) } }
                    .onChange(of:anchor) { _,_ in proposal = nil;unchanged = false }
                Picker("First source",selection:$first) { ForEach(groups) { Text($0.house.name).tag($0.id) } }.onChange(of:first) { _,_ in resetPair() }
                if let group = groups.first(where:{$0.id == first}) { FeatureSelectionPlan(house:group.house,selected:$a).frame(height:250) }
                Picker("Second source",selection:$second) { ForEach(groups) { Text($0.house.name).tag($0.id) } }.onChange(of:second) { _,_ in resetPair() }
                if let group = groups.first(where:{$0.id == second}) { FeatureSelectionPlan(house:group.house,selected:$b).frame(height:250) }
                Button("Find doorway and corner matches") { findConnections() }.disabled(pair == nil)
                if let discovery {
                    Text("Proposals are geometric matches. Confirm the same physical features before adding a connection.").font(.caption).foregroundStyle(.secondary)
                    ForEach(Array(discovery.proposals.prefix(8).enumerated()),id:\.element.id) { index,item in
                        Button {
                            guard isCurrent,!busy else { return }
                            a = item.constraint.pairs.map(\.first);b = item.constraint.pairs.map(\.second)
                            proposal = nil;unchanged = false;error = nil
                        } label: {
                            VStack(alignment:.leading) {
                                HStack { Text("Review proposed connection");Text(index+1,format:.number) }
                                HStack { Text("Supporting corners");Text(item.supportingCorners,format:.number) }.font(.caption)
                            }
                        }
                    }
                    if discovery.requiresCornerReview { Text("Some corners have more than one possible match. Select the same physical features manually.").font(.caption).foregroundStyle(.secondary) }
                    if discovery.proposals.count > 8 { Text("More placements are possible. Select matching features manually if none of these fit.").font(.caption).foregroundStyle(.secondary) }
                    if discovery.exceedsMatchLimit { Text("Some proposals have too many points for one connection. Select matching features manually.").font(.caption).foregroundStyle(.secondary) }
                    if discovery.proposals.isEmpty { Text("No supported connection found. Select matching features manually.").font(.caption) }
                }
                Button("Add confirmed matching pair") { addConnection() }
                    .disabled(pair == nil || a.count < 2 || a.count != b.count || a.count > 100 || constraints.count >= 200)
                Button("Clear matches") { a = [];b = [];proposal = nil;unchanged = false }
                Text("\(constraints.count) source connections").font(.caption)
                ForEach(constraints,id:\.self) { constraint in
                    HStack {
                        VStack(alignment:.leading) {
                            Text((groups.first(where:{$0.id == constraint.first})?.house.name ?? constraint.first)+" ↔ "+(groups.first(where:{$0.id == constraint.second})?.house.name ?? constraint.second)).font(.caption)
                            HStack { Text(constraint.pairs.count,format:.number);Text("point pairs") }.font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(role:.destructive) {
                            guard isCurrent,!busy,let index = constraints.firstIndex(of:constraint) else { return }
                            constraints.remove(at:index);proposal = nil;unchanged = false
                        } label: { Image(systemName:"minus.circle") }.accessibilityLabel("Remove source connection")
                    }
                }
                Button("Preview joint placement") { preview() }.disabled(constraints.isEmpty)
                if busy { ProgressView() }
                if unchanged { Text("No placement changes are needed.").font(.caption) }
                if let proposal {
                    AdjustablePlanPreview(house:proposal.architecturalHouse).frame(height:380)
                    Text("Residuals are not physical accuracy").font(.caption).foregroundStyle(.secondary)
                    Button("Apply joint placement to draft") {
                        guard isCurrent,!busy,self.proposal == proposal else { error = AppLanguage.text("The draft changed. Reopen joint placement.");return }
                        applied = true;generation = UUID();floor = proposal
                        self.proposal = nil;constraints = [];discovery = nil;a = [];b = []
                    }
                }
                Button("Clear connections") { constraints = [];a = [];b = [];discovery = nil;proposal = nil;unchanged = false }
                if let error { Text(error).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
            }.padding().disabled(busy || !isCurrent)
        }.navigationTitle("Joint source placement")
            .task {
                active = true
                guard baseline == nil else {
                    if !isCurrent && !applied { invalidated = true;error = AppLanguage.text("The draft changed. Reopen joint placement.") }
                    return
                }
                do { groups = try JointRoomPlacement.groups(floor);first = groups.first?.id ?? "";second = groups.dropFirst().first?.id ?? "";anchor = first;baseline = floor }
                catch { self.error = AppLanguage.text("Source ownership is ambiguous. Use individual feature matching first.") }
            }
            .onChange(of:a) { _,_ in proposal = nil;unchanged = false }
            .onChange(of:b) { _,_ in proposal = nil;unchanged = false }
            .onChange(of:floor) { _,_ in
                guard !applied else { return }
                invalidated = true;generation = UUID();worker?.cancel();worker = nil;busy = false
                constraints = [];resetPair();error = AppLanguage.text("The draft changed. Reopen joint placement.")
            }
            .onDisappear { active = false;generation = UUID();worker?.cancel();worker = nil;busy = false }
    }
    private func resetPair() { a = [];b = [];discovery = nil;proposal = nil;unchanged = false }
    private func addConnection() {
        guard isCurrent,!busy,let (first,second) = pair,constraints.count < 200 else { return }
        do {
            let constraint = try JointRoomPlacement.makeConstraint(first:first,second:second,firstPoints:a,secondPoints:b)
            guard !constraints.contains(where:{JointRoomPlacement.sameConnection($0,constraint)}) else { error = AppLanguage.text("This source connection is already confirmed.");return }
            constraints.append(constraint);a = [];b = [];proposal = nil;unchanged = false;error = nil
        } catch { self.error = AppLanguage.text("Matching features are inconsistent. Choose distinct points from the two displayed sources.") }
    }
    private func findConnections() {
        guard isCurrent,!busy,let (first,second) = pair else { return }
        let snapshot = floor,epoch = UUID();generation = epoch;busy = true;discovery = nil;proposal = nil;unchanged = false;error = nil
        worker = Task {
            defer { if generation == epoch { busy = false;worker = nil } }
            do {
                let result = try await BackgroundWork.run { try JointRoomPlacement.discoverConnections(first:first,second:second) }
                guard !Task.isCancelled,active,generation == epoch,isCurrent,floor == snapshot else { return }
                discovery = result
            } catch { if !Task.isCancelled,active,generation == epoch,isCurrent,floor == snapshot { self.error = AppLanguage.text("Source ownership is ambiguous. Use individual feature matching first.") } }
        }
    }
    private func preview() {
        guard isCurrent,!busy,!constraints.isEmpty else { return }
        let snapshot = floor,groups = groups,constraints = constraints,anchor = anchor,epoch = UUID()
        generation = epoch;busy = true;proposal = nil;unchanged = false;error = nil
        worker = Task {
            defer { if generation == epoch { busy = false;worker = nil } }
            do {
                let result = try await BackgroundWork.run {
                    let record = try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:anchor)
                    return try JointRoomPlacement.applying(record,to:snapshot)
                }
                guard !Task.isCancelled,active,generation == epoch,isCurrent,floor == snapshot else { return }
                unchanged = result == snapshot;proposal = unchanged ? nil : result
            } catch { if !Task.isCancelled,active,generation == epoch,isCurrent,floor == snapshot { self.error = AppLanguage.text("Placement is ambiguous, disconnected or inconsistent. Check all matching features.") } }
        }
    }
}
