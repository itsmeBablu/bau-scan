import SwiftUI
import ImageIO
import UniformTypeIdentifiers

struct SurveyPhotoGallery: View {
    let photos: [SurveyPhotoImage]
    let initial: UUID
    var flyTo: ((SurveyPhotoImage) -> Void)?

    @State private var selected: UUID?
    @State private var chromeVisible = true
    @State private var savingPhoto = false
    @State private var saveURL: URL?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    private var currentIndex: Int {
        photos.firstIndex { $0.id == (selected ?? initial) } ?? 0
    }

    private var current: SurveyPhotoImage? {
        photos.indices.contains(currentIndex) ? photos[currentIndex] : nil
    }

    private func selectPrevious() {
        guard currentIndex > 0 else { return }
        selected = photos[currentIndex - 1].id
    }

    private func selectNext() {
        guard currentIndex + 1 < photos.count else { return }
        selected = photos[currentIndex + 1].id
    }

    var body: some View {
        NavigationStack {
            ZStack {
                (chromeVisible ? DS.ColorToken.surface.color : DS.ColorToken.onBrand.color)
                    .ignoresSafeArea()
                TabView(selection: $selected) {
                    ForEach(photos) { photo in
                        SurveyPhotoCanvas(
                            data: photo.jpegData,
                            cameraPose: photo.photo.pose,
                            onSingleTap: {
                                withAnimation(.easeInOut(duration: DS.Motion.transition)) {
                                    chromeVisible.toggle()
                                }
                            }
                        )
                        .tag(Optional(photo.id))
                    }
                }
                #if os(iOS)
                .tabViewStyle(.page(indexDisplayMode: .never))
                #endif
                .ignoresSafeArea(edges: chromeVisible ? [] : .all)
            }
            .safeAreaInset(edge: .bottom) {
                if chromeVisible {
                    bottomChrome
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle(current?.title ?? "Survey photos")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(chromeVisible ? .visible : .hidden, for: .navigationBar)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItemGroup {
                    if let current {
                        ShareLink(
                            item: SurveyPhotoTransfer(data: current.jpegData, filename: ArchivePath.component(current.title) + ".jpg"),
                            preview: SharePreview(current.title)
                        ) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        Button("Save to Files", systemImage: "arrow.down.circle") {
                            saveCurrentPhotoToFiles(current)
                        }
                    }
                    if let flyTo, let current {
                        Button("Go to camera", systemImage: "viewfinder") {
                            flyTo(current)
                            dismiss()
                        }
                    }
                }
            }
            #if os(macOS)
            .background {
                Group {
                    Button("") { selectPrevious() }.keyboardShortcut(.leftArrow, modifiers: [])
                    Button("") { selectNext() }.keyboardShortcut(.rightArrow, modifiers: [])
                }
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            #endif
        }
        .onAppear { selected = initial }
        .onDisappear { cleanupSavedTemp() }
        .fileExporter(isPresented: $savingPhoto, items: saveURL.map { [$0] } ?? [], contentTypes: [.jpeg]) { result in
            if case .failure(let failure) = result {
                error = failure.localizedDescription
            }
            cleanupSavedTemp()
        }
        .alert("Photo export", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: {
            Text(error ?? "")
        }
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        #else
        .frame(minWidth: 640, minHeight: 520)
        #endif
    }

    private var bottomChrome: some View {
        VStack(spacing: DS.Spacing.s) {
            if photos.count > 1 {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: DS.Spacing.xs) {
                            ForEach(photos) { photo in
                                let active = photo.id == (selected ?? initial)
                                Button {
                                    selected = photo.id
                                } label: {
                                    SurveyPhotoThumbnailView(data: photo.jpegData)
                                        .frame(width: active ? 48 : 34, height: 48)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.compact, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: DS.Radius.compact, style: .continuous)
                                                .stroke(DS.ColorToken.brand.color, lineWidth: active ? DS.Spacing.xs / 2 : 0)
                                        )
                                }
                                .buttonStyle(.plain)
                                .id(photo.id)
                            }
                        }
                        .padding(.horizontal, DS.Spacing.l)
                    }
                    .scrollIndicators(.hidden)
                    .frame(height: 52)
                    .onAppear { proxy.scrollTo(selected ?? initial, anchor: .center) }
                    .onChange(of: selected) { _, next in
                        if let next {
                            withAnimation(.easeInOut(duration: DS.Motion.transition)) {
                                proxy.scrollTo(next, anchor: .center)
                            }
                        }
                    }
                }
            }
            HStack {
                Text("\(photos.isEmpty ? 0 : currentIndex + 1) / \(photos.count)")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                Spacer()
                Text("Scan coordinates · not GPS")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, DS.Spacing.l)
        }
        .padding(.vertical, DS.Spacing.s)
        .dsMaterial()
    }

    private func saveCurrentPhotoToFiles(_ photo: SurveyPhotoImage) {
        cleanupSavedTemp()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("photo-save-" + UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(ArchivePath.component(photo.title)).appendingPathExtension("jpg")
            try photo.jpegData.write(to: url, options: .atomic)
            saveURL = url
            savingPhoto = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func cleanupSavedTemp() {
        if let saveURL {
            try? FileManager.default.removeItem(at: saveURL.deletingLastPathComponent())
            self.saveURL = nil
        }
    }
}

private struct SurveyPhotoTransfer: Transferable {
    let data: Data
    let filename: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .jpeg) { item in
            item.data
        }
        .suggestedFileName { $0.filename }
    }
}

struct SurveyPhotoCanvas: View {
    let data: Data
    var cameraPose: [Double]? = nil
    var onSingleTap: (() -> Void)? = nil

    @State private var image: CGImage?
    @State private var failed = false
    @State private var scale: CGFloat = 1
    @GestureState private var pinchDelta: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var dragDelta: CGSize = .zero

    private var effectiveScale: CGFloat {
        min(6, max(1, scale * pinchDelta))
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if let image {
                    let liveScale = effectiveScale
                    let liveOffset = clampedOffset(
                        CGSize(width: offset.width + dragDelta.width, height: offset.height + dragDelta.height),
                        container: geometry.size,
                        image: image,
                        at: liveScale
                    )
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(liveScale)
                        .offset(liveOffset)
                        .clipped()
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) {
                            withAnimation(.spring(duration: 0.25)) {
                                if scale > 1.05 {
                                    scale = 1
                                    offset = .zero
                                } else {
                                    scale = 2.5
                                }
                            }
                        }
                        .onTapGesture {
                            onSingleTap?()
                        }
                        .gesture(
                            DragGesture(minimumDistance: 6)
                                .updating($dragDelta) { value, state, _ in
                                    state = value.translation
                                }
                                .onEnded { value in
                                    let combined = CGSize(
                                        width: offset.width + value.translation.width,
                                        height: offset.height + value.translation.height
                                    )
                                    offset = clampedOffset(combined, container: geometry.size, image: image, at: scale)
                                },
                            including: scale > 1.02 ? .all : .none
                        )
                        .simultaneousGesture(
                            MagnifyGesture()
                                .updating($pinchDelta) { value, state, _ in
                                    state = value.magnification
                                }
                                .onEnded { value in
                                    let target = min(6, max(1, scale * value.magnification))
                                    if target < 1.05 {
                                        withAnimation(.spring(duration: 0.25)) {
                                            scale = 1
                                            offset = .zero
                                        }
                                    } else {
                                        scale = target
                                        offset = clampedOffset(offset, container: geometry.size, image: image, at: target)
                                    }
                                }
                        )
                } else if failed {
                    ContentUnavailableView("Photo unavailable", systemImage: "photo.badge.exclamationmark")
                } else {
                    ProgressView("Loading photo…")
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .overlay(alignment: .bottomTrailing) {
                if scale > 1.05 {
                    Button {
                        withAnimation(.spring(duration: 0.25)) {
                            scale = 1
                            offset = .zero
                        }
                    } label: {
                        Text("\(Int((scale * 100).rounded()))%")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .padding(.horizontal, DS.Spacing.m)
                            .padding(.vertical, DS.Spacing.xs)
                    }
                    .buttonStyle(.plain)
                    .dsMaterial(in: Capsule())
                    .padding(DS.Spacing.m)
                }
            }
        }
        .task(id: data) {
            image = nil
            failed = false
            scale = 1
            offset = .zero
            let decoded = try? await PhotoThumbnailCache.shared.image(data: data, maximumPixelSize: 2048, cameraPose: cameraPose)
            guard !Task.isCancelled else { return }
            image = decoded
            failed = decoded == nil
        }
        .onDisappear { image = nil }
    }

    private func clampedOffset(_ raw: CGSize, container: CGSize, image: CGImage, at scale: CGFloat) -> CGSize {
        guard scale > 1.01, container.width > 0, container.height > 0, image.width > 0, image.height > 0 else {
            return .zero
        }
        let fit = min(container.width / CGFloat(image.width), container.height / CGFloat(image.height))
        let fittedWidth = CGFloat(image.width) * fit * scale
        let fittedHeight = CGFloat(image.height) * fit * scale
        let maxX = max(0, (fittedWidth - container.width) * 0.5)
        let maxY = max(0, (fittedHeight - container.height) * 0.5)
        return CGSize(
            width: min(maxX, max(-maxX, raw.width)),
            height: min(maxY, max(-maxY, raw.height))
        )
    }
}
