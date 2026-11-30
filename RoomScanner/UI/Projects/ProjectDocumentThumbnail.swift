import SwiftUI

struct ProjectDocumentThumbnail:View {
    let file:ProjectArtifactFile
    @State private var image:CGImage?
    var body:some View {
        Group {
            if let image {
                Image(decorative:image,scale:1).resizable().scaledToFit()
            } else {
                Image(systemName:"doc.text").font(.largeTitle)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .task(id:file.url.path+String(file.bytes)+file.modified.description) {
                image = nil
                guard file.url.pathExtension.lowercased() == "pdf" else { return }
                do {
                    let thumbnail = try await PDFThumbnailCache.shared.image(file.url)
                    guard !Task.isCancelled else { return }; image = thumbnail
                } catch { image = nil }
            }
            .onDisappear { image = nil }
    }
}
