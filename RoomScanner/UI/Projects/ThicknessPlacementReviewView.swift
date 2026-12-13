import SwiftUI

struct ThicknessPlacementReviewView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    let wallIDs:Set<UUID>
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @State private var fixed = ""
    @State private var moving = ""
    @State private var proposal:ThicknessPlacementProposal.Proposal?
    @State private var error:String?
    @State private var busy = false
    @State private var worker:Task<Void,Never>?
    private struct Choice:Identifiable {
        var room:FloorPlan;var wall:Wall
        var id:String { room.id.uuidString+"/"+wall.id.uuidString }
    }
    private var choices:[Choice] {
        floor.observationHouse.allRooms.flatMap { room in
            room.walls.filter { wallIDs.contains($0.id) }.map { Choice(room:room,wall:$0) }
        }.sorted { $0.id < $1.id }
    }
    var body:some View {
        ScrollView {
            VStack(spacing:DS.Spacing.m) {
                Text("Choose which room stays fixed and which source group moves. Local room dimensions stay unchanged. This field constraint does not establish independent registration accuracy.").font(.callout)
                Picker("Fixed room side",selection:$fixed) {
                    Text("Choose wall").tag("")
                    ForEach(choices) { Text($0.room.name+" · "+String($0.wall.id.uuidString.prefix(8))).tag($0.id) }
                }.onChange(of:fixed) { _,_ in proposal = nil }
                Picker("Moving room side",selection:$moving) {
                    Text("Choose wall").tag("")
                    ForEach(choices) { Text($0.room.name+" · "+String($0.wall.id.uuidString.prefix(8))).tag($0.id) }
                }.onChange(of:moving) { _,_ in proposal = nil }
                Button("Preview field-thickness placement") { preview() }.disabled(fixed.isEmpty || moving.isEmpty || fixed == moving)
                if busy { ProgressView() }
                if let proposal {
                    AdjustablePlanPreview(house:proposal.house).frame(height:380)
                    Text(AppLanguage.format("Proposed source translation: %@ m",[proposal.translation.length.formatted(.number.locale(locale).precision(.fractionLength(3)))],locale:locale)).font(.caption)
                    Text("Original scans and locked field values stay unchanged. Affected old registration evidence is retained as history, not reused as measured thickness.").font(.caption)
                    Button("Apply field placement to draft") { apply(proposal) }
                }
                if let error { Text(error).font(.caption).foregroundStyle(DS.ColorToken.warning.color) }
            }.padding().disabled(busy)
        }.navigationTitle("Field-thickness placement")
            .onDisappear { worker?.cancel();worker = nil }
    }
    private func preview() {
        guard !busy,let a = choices.first(where:{$0.id == fixed}),let b = choices.first(where:{$0.id == moving}) else { return }
        let snapshot = floor;busy = true;proposal = nil
        worker = Task {
            defer { busy = false }
            do {
                let result = try await BackgroundWork.run { try ThicknessPlacementProposal.propose(snapshot,fixedRoomID:a.room.id,fixedWallID:a.wall.id,movingRoomID:b.room.id,movingWallID:b.wall.id) }
                guard !Task.isCancelled else { return }
                guard floor == snapshot else { error = AppLanguage.text("The draft changed. Preview the correction again.");return }
                proposal = result;error = nil
            } catch { if !Task.isCancelled { self.error = AppLanguage.text("Placement needs a confirmed thickness, parallel opposing faces, independent ownership and no new room overlap or competing locks.") } }
        }
    }
    private func apply(_ proposal:ThicknessPlacementProposal.Proposal) {
        guard !busy else { return };busy = true
        let snapshot = floor
        worker = Task {
            defer { busy = false }
            do {
                let result = try await BackgroundWork.run { try ThicknessPlacementProposal.applying(proposal,to:snapshot) }
                guard !Task.isCancelled else { return }
                guard floor == snapshot else { error = AppLanguage.text("The draft changed. Preview the correction again.");return }
                floor = result;dismiss()
            } catch { if !Task.isCancelled { self.error = AppLanguage.text("The draft changed or the placement conflicts with current evidence. Preview again.") } }
        }
    }
}
