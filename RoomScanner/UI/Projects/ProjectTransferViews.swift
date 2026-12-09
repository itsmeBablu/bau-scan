import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let dwalkProject = UTType(exportedAs:"io.github.itsmebablu.dwalkscan.project",conformingTo:.package)
}
enum ProjectDataLocation {
    static func local(_ location:StorageLocation) -> URL { RootView.hasForcedRoot ? location.documentsURL : StorageLocation.local().documentsURL }
    static func roots(_ location:StorageLocation) -> [String:URL] {
        var result = ["local":local(location)]
        if location.kind == .iCloud { result["icloud"] = location.documentsURL }; return result
    }
    static func cleanBin(_ location:StorageLocation) async {
        let root = local(location),roots = roots(location)
        do { _ = try await BackgroundWork.run(priority:.utility) { try ProjectTransferPackage.recoverImports(root:root) } }
        catch { PerformanceTrace.event("ProjectImportRecoveryDeferred") }
        do { try await BackgroundWork.run(priority:.utility) { try ProjectBinStore.purgeExpired(root:root,roots:roots) } }
        catch { PerformanceTrace.event("ProjectBinCleanupDeferred") } // Retain journal; Bin screen exposes retry/errors.
    }
}

struct ProjectShareView:View {
    let project:RenovationProject
    let index:ProjectIndex
    let entries:[ProjectLibraryEntry]
    let notesRoot:URL
    @Environment(\.dismiss) private var dismiss
    @State private var file:URL?
    @State private var error:String?
    @State private var scratch:URL?
    @State private var savingPackage = false
    var body:some View {
        NavigationStack {
            ProjectExportSheetContent(
                projectID:project.id,
                projectName:project.name,
                root:notesRoot,
                entries:entries,
                project:project,
                index:index
            ) {
                Section("AirDrop · Entire project") {
                    Text("Includes original scans, Studio designs, photos, voice notes and project details.").font(.caption).foregroundStyle(.secondary)
                    if let file {
                        ShareLink(item:file) {
                            Label("AirDrop / Share entire project",systemImage:"square.and.arrow.up")
                        }
                        Button { savingPackage = true } label: {
                            Label("Save project package to Files",systemImage:"arrow.down.circle")
                        }
                    } else if let error {
                        Label(error,systemImage:"exclamationmark.triangle").font(.caption).foregroundStyle(DS.ColorToken.error.color)
                    } else {
                        HStack(spacing:DS.Spacing.m) {
                            ProgressView().controlSize(.small)
                            Text("Preparing entire project…").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Export")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
            .fileExporter(isPresented:$savingPackage,items:file.map { [$0] } ?? [],contentTypes:[.dwalkProject]) { result in
                if case .failure(let failure) = result { error = failure.localizedDescription }
            }
        }.task {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("project-share-"+UUID().uuidString)
            scratch = folder
            let target = folder.appendingPathComponent(ArchivePath.component(project.name)).appendingPathExtension(ProjectTransferPackage.fileExtension)
            do {
                try await BackgroundWork.run { try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:notesRoot,to:target) }
                guard !Task.isCancelled else { try? FileManager.default.removeItem(at:folder); return }; file = target
            } catch {
                try? FileManager.default.removeItem(at:folder)
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }.onDisappear {
            // An in-flight worker owns cleanup until it observes cancellation.
            if file != nil || error != nil,let scratch { try? FileManager.default.removeItem(at:scratch) }
        }
    }

}

struct ProjectReceiveView:View {
    let source:URL
    let location:StorageLocation
    var onImported:(UUID)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var error:String?
    @State private var busy = true
    var body:some View {
        NavigationStack {
            Group {
                if let error { ContentUnavailableView("Project import failed",systemImage:"exclamationmark.triangle",description:Text(error)) }
                else { DWalkLoadingView(title:"Receiving project…") }
            }.navigationTitle("Received project")
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() }.disabled(busy) } }
        }.interactiveDismissDisabled(busy).task {
            let accessing = source.startAccessingSecurityScopedResource()
            defer { if accessing { source.stopAccessingSecurityScopedResource() }; busy = false }
            let root = ProjectDataLocation.local(location)
            do {
                // Import is a durable transaction: navigation must not cancel halfway through publication.
                let id = try await Task.detached(priority:.userInitiated) { try ProjectTransferPackage.receive(source,root:root) }.value
                onImported(id); dismiss()
            } catch { self.error = error.localizedDescription }
        }
    }
}

struct ProjectBinView:View {
    let location:StorageLocation
    @Environment(RoomStore.self) private var store
    @State private var items:[ProjectBinStore.Item] = []
    @State private var busy = false
    @State private var error:String?
    var body:some View {
        List {
            Text("Projects can be restored for five days. Expired items are permanently deleted when the app can run cleanup.").font(.caption)
            ForEach(items) { item in
                VStack(alignment:.leading,spacing:DS.Spacing.s) {
                    Label(item.name,systemImage:"trash")
                    LabeledContent("Expires",value:item.expiresAt.formatted(date:.abbreviated,time:.shortened)).font(.caption)
                    Button("Restore project") { restore(item.id) }.disabled(busy || Date() >= item.expiresAt || item.state != "stored")
                }
            }
            if items.isEmpty && !busy { Text("Bin is empty") }
            if busy { DWalkLoadingView().frame(height:100) }
            if let error { Text(error).foregroundStyle(DS.ColorToken.error.color) }
            Button("Refresh") { Task { await reload() } }.disabled(busy)
        }.navigationTitle("Bin").task { await reload() }
    }
    private func reload() async {
        guard !busy else { return }; busy = true; defer { busy = false }
        let root = ProjectDataLocation.local(location),roots = ProjectDataLocation.roots(location)
        do {
            items = try await BackgroundWork.run {
                try ProjectBinStore.purgeExpired(root:root,roots:roots)
                return try ProjectBinStore.list(root:root,roots:roots)
            }; error = nil
        } catch { self.error = error.localizedDescription }
    }
    private func restore(_ id:UUID) {
        guard !busy else { return }; busy = true
        let root = ProjectDataLocation.local(location),roots = ProjectDataLocation.roots(location)
        Task { @MainActor in
            do {
                try await Task.detached { try ProjectBinStore.restore(id,root:root,roots:roots) }.value
                store.reload()
                busy = false; await reload()
            } catch { self.error = error.localizedDescription; busy = false }
        }
    }
}

/// Portable project browsing on Mac; uses the existing native item destinations.
struct ReceivedProjectsView:View {
    let location:StorageLocation
    var projectID:UUID? = nil
    @State private var workspace = RenovationWorkspace()
    @State private var received:Set<UUID> = []
    @State private var sharing:RenovationProject?
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            List {
                ForEach(workspace.index.projects.filter { projectID == nil || $0.id == projectID }) { project in
                    Section(project.name) {
                        if received.contains(project.id) { Label("Received",systemImage:"arrow.down.circle") }
                        if !project.notes.isEmpty { Text(project.notes) }
                        ForEach(project.references) { ref in
                            if let entry = workspace.destination(ref) { NavigationLink(entry.title,value:ref) }
                        }
                        Button("Share entire project",systemImage:"square.and.arrow.up") { sharing = project }.disabled(project.isUnsorted)
                    }
                }
                if let error = workspace.error { Text(error) }
            }.navigationTitle("Projects")
                .navigationDestination(for:ProjectReference.self) { ref in
                    if let entry = workspace.destination(ref) { RenovationItemDestination(entry:entry) }
                }
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }.environment(workspace)
            .sheet(item:$sharing) { project in ProjectShareView(project:project,index:workspace.index,entries:workspace.entries,notesRoot:workspace.notesRoot) }
            .task {
                await workspace.reloadAndWait(location:location)
                let root = workspace.notesRoot,ids = workspace.index.projects.map(\.id)
                do { received = try await BackgroundWork.run { Set(try ids.filter { try ProjectReceiptStore.read(root:root,id:$0) != nil }) } }
                catch { workspace.error = error.localizedDescription }
            }
        #if os(macOS)
        .frame(minWidth:700,minHeight:500)
        #endif
    }
}
