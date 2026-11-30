import SwiftUI
import QuickLook

struct ProjectRecentEvidenceView: View {
    let projectID:UUID
    @Environment(RenovationWorkspace.self) private var workspace
    @Environment(\.locale) private var locale
    @State private var summary = ProjectEvidenceSummaryCache.Summary()
    @State private var selected:ProjectPhotoAsset?
    private var project:RenovationProject? { workspace.project(projectID) }
    var body:some View {
        VStack(alignment:.leading,spacing:DS.Spacing.xl) {
            ProjectMediaPreviews(projectID:projectID,photos:summary.photos,onPhoto:{ selected = $0 })
            VStack(alignment:.leading,spacing:DS.Spacing.m) {
                HStack {
                    Text("Recent voice notes").font(.headline); Spacer()
                    NavigationLink { ProjectVoiceNotesView(projectID:projectID) } label: { Label("See All",systemImage:"chevron.right").labelStyle(.iconOnly).font(.body.weight(.light)).frame(width:DS.Size.minimumTouchTarget,height:DS.Size.minimumTouchTarget) }
                }
                if summary.voices.isEmpty { Text("No voice notes yet").foregroundStyle(.secondary) }
                ForEach(Array(summary.voices.prefix(2))) { note in
                    InlineVoiceNoteRow(note:note,root:workspace.notesRoot,
                        subtitle:workspace.entry(note.reference).map { workspace.title($0,locale:locale) } ?? note.reference.itemID.uuidString,
                        displayTitle:VoiceNoteDisplayName.title(note,summary:workspace.scanSummaries[note.reference.id],locale:locale))
                }
            }.dsCard()
            VStack(alignment:.leading,spacing:DS.Spacing.m) {
                Text("Project notes").font(.headline)
                if let text = project?.notes,!text.isEmpty { Text(text).lineLimit(3).foregroundStyle(.secondary) }
                NavigationLink { ProjectWrittenNotesView(projectID:projectID) } label: { Label("Project notes",systemImage:"note.text") }
                NavigationLink { ProjectPinsView(projectID:projectID) } label: { Label("Notes & task pins",systemImage:"mappin") }
                HStack {
                    Label(String(summary.photoCount),systemImage:"photo").accessibilityLabel("Photos")
                    Label(String(summary.voiceCount),systemImage:"waveform").accessibilityLabel("Voice notes")
                    Label(String(summary.writtenCount),systemImage:"note.text").accessibilityLabel("Written notes")
                }.font(.caption).foregroundStyle(.secondary)
                ForEach(Array(Set(summary.warnings)).sorted(),id:\.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
            }.dsCard()
        }
        .task(id:projectID.uuidString+workspace.notesRoot.path+String(workspace.catalogueRevision)+locale.identifier) {
            let entries = project?.references.compactMap(workspace.entry).map { workspace.localizedEntry($0,locale:locale) } ?? []
            let root = workspace.notesRoot,summaries = workspace.scanSummaries
            do {
                let result = try await ProjectEvidenceSummaryCache.shared.summary(projectID:projectID,entries:entries,notesRoot:root,summaries:summaries)
                guard !Task.isCancelled else { return }; summary = result
            } catch { if !Task.isCancelled { summary = .init(warnings:[error.localizedDescription]) } }
        }
        .sheet(item:$selected) { asset in ProjectPhotoGallery(assets:summary.photos,initial:asset.id) }
    }
}

private struct ProjectMediaPreviews:View {
    let projectID:UUID
    let photos:[ProjectPhotoAsset]
    let onPhoto:(ProjectPhotoAsset)->Void
    @Environment(RoomStore.self) private var store
    @State private var files:[ProjectArtifactFile] = []
    @State private var error:String?
    @State private var preview:URL?
    private var root:URL { RootView.hasForcedRoot ? store.location.documentsURL : StorageLocation.local().documentsURL }
    private func imageFile(_ file:ProjectArtifactFile) -> Bool { ["jpg","jpeg","png","heic"].contains(file.url.pathExtension.lowercased()) }
    var body:some View {
        VStack(alignment:.leading,spacing:DS.Spacing.xl) {
            HStack {
                Text("Photos").font(.headline); Spacer()
                NavigationLink { ProjectPhotosView(projectID:projectID) } label:{ Label("See All",systemImage:"chevron.right").labelStyle(.iconOnly).font(.body.weight(.light)).frame(width:DS.Size.minimumTouchTarget,height:DS.Size.minimumTouchTarget) }
            }
            ScrollView(.horizontal) {
                LazyHStack(alignment:.top,spacing:DS.Spacing.m) {
                    ForEach(photos) { asset in
                        Button { onPhoto(asset) } label: {
                            VStack(alignment:.leading,spacing:DS.Spacing.xs) {
                                ProjectPhotoThumbnail(asset:asset).frame(width:160,height:120).clipShape(RoundedRectangle(cornerRadius:DS.Radius.thumbnail))
                                Text(asset.title).font(.caption).lineLimit(2).frame(width:160,alignment:.leading)
                            }
                        }.buttonStyle(.plain)
                    }
                    ForEach(files.filter(imageFile)) { file in fileCard(file) }
                }
            }.scrollIndicators(.hidden)
            ForEach([ProjectArtifactCategory.all,.reports]) { category in
                VStack(alignment:.leading,spacing:DS.Spacing.m) {
                    HStack {
                        Text(LocalizedStringKey(category == .all ? "Files" : "Reports and exports")).font(.headline); Spacer()
                        NavigationLink { ProjectDeliverablesView(projectID:projectID) } label:{ Label("See All",systemImage:"chevron.right").labelStyle(.iconOnly).font(.body.weight(.light)).frame(width:DS.Size.minimumTouchTarget,height:DS.Size.minimumTouchTarget) }

                    }
                    let items = files.filter { !imageFile($0) && (category == .reports ? $0.category == .reports : $0.category != .reports) }
                    if items.isEmpty { Text("No exports yet").font(.caption).foregroundStyle(.secondary) }
                    else {
                        ScrollView(.horizontal) {
                            LazyHStack(alignment:.top,spacing:DS.Spacing.m) { ForEach(Array(items.prefix(6))) { file in fileCard(file) } }
                        }.scrollIndicators(.hidden)
                    }
                }
            }
        }
        .task(id:root.path+projectID.uuidString) {
            let destination = root,id = projectID
            do {
                let loaded = try await BackgroundWork.run { try ProjectArtifacts.inspect(root:destination,projectID:id) }
                guard !Task.isCancelled else { return }; files = loaded
            } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
        .quickLookPreview($preview)
        .alert("Unable to import",isPresented:Binding(get:{ error != nil },set:{ if !$0 { error = nil } })) { Button("OK") { error = nil } } message:{ Text(error ?? "") }
    }
    private func fileCard(_ file:ProjectArtifactFile) -> some View {
        Button { preview = file.url } label: {
            VStack(alignment:.leading,spacing:DS.Spacing.xs) {
                ZStack(alignment:.topTrailing) {
                    if imageFile(file) { ProjectAttachmentThumbnail(file:file).frame(width:160,height:120) }
                    else { ProjectDocumentThumbnail(file:file).frame(width:160,height:120) }
                    Text(file.url.pathExtension.uppercased()).font(.caption2).padding(DS.Spacing.xs).dsMaterial(in:Capsule())
                }.clipShape(RoundedRectangle(cornerRadius:DS.Radius.thumbnail))
                Text(file.url.deletingPathExtension().lastPathComponent).font(.caption).lineLimit(2).frame(width:160,alignment:.leading)
                Text(file.modified,style:.date).font(.caption2).foregroundStyle(.secondary)
            }
        }.buttonStyle(.plain)
    }
}
private struct ProjectAttachmentThumbnail:View {
    let file:ProjectArtifactFile
    @State private var image:CGImage?
    var body:some View {
        Group {
            if let image { Image(decorative:image,scale:1).resizable().scaledToFit() }
            else { Image(systemName:"photo") }
        }.task(id:file.id) {
            guard file.bytes <= 20*1_048_576 else { return }
            do {
                let url = file.url
                let data = try await BackgroundWork.run { try SafePackageRead.data(url,root:url.deletingLastPathComponent(),maximum:20*1_048_576) }
                let thumbnail = try await PhotoThumbnailCache.shared.image(data:data)
                guard !Task.isCancelled else { return }; image = thumbnail
            } catch { image = nil }
        }.onDisappear { image = nil }
    }
}
