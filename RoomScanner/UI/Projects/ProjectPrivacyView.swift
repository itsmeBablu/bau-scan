import SwiftUI

struct ProjectPrivacyView: View {
    var projectID: UUID? = nil
    @Environment(RoomStore.self) private var store
    @State private var workspace = RenovationWorkspace()
    @State private var confirming = false
    @State private var selected: UUID?
    @State private var busy = false
    @State private var result: String?
    var body: some View {
        List {
            Section("Project data") {
                Text("Projects move to the Bin for five days. Shared copies and data needed by other projects are retained.")
                ForEach(workspace.index.projects.filter { projectID == nil || $0.id == projectID }) { project in
                    Button(role:.destructive) { selected = project.id; confirming = true } label: { Label(project.isUnsorted ? AppLanguage.text("Unsorted") : project.name,systemImage:"trash") }
                }
                if projectID == nil {
                    Button("Move all projects to Bin",role:.destructive) { selected = nil; confirming = true }.disabled(workspace.index.projects.isEmpty)
                }
            }.disabled(busy || workspace.loading)
            if busy { ProgressView("Deleting project data…") }
            if let result { Text(result) }
            if let error = workspace.error { Text(error).foregroundStyle(DS.ColorToken.error.color) }
        }.navigationTitle("Project privacy").task { await workspace.reload(location:store.location) }
            .confirmationDialog("Move projects to Bin?",isPresented:$confirming,titleVisibility:.visible) {
                Button("Move to Bin",role:.destructive) { remove() }
                Button("Cancel",role:.cancel) {}
            } message: { Text("You can restore projects from Settings → Storage → Bin for five days. Offline libraries must be connected first.") }
    }
    private func remove() {
        busy = true
        let index = workspace.index, selected = selected
        let local = RootView.hasForcedRoot ? store.location.documentsURL : StorageLocation.local().documentsURL
        var roots = ["local":local]
        if store.isCloud { roots["icloud"] = store.location.documentsURL }
        let connectedRoots = roots
        Task {
            defer { busy = false }
            do {
                _ = try await Task.detached(priority:.userInitiated) { try ProjectBinStore.move(index:index,roots:connectedRoots,root:local,projectID:selected) }.value
                store.reload(); await workspace.reload(location:store.location)
                result = AppLanguage.text("Project moved to Bin. You can restore it for five days.")
            } catch { result = error.localizedDescription+" "+AppLanguage.text("Project removal could not finish. Recovery data is retained; refresh before retrying.") }
        }
    }
}
