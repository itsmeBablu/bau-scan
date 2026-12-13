import SwiftUI

/// Virtual albums keep original JPEGs and library-scoped photo identities intact.
enum PhotoAlbumGrouping {
    struct Floor: Identifiable {
        let id: String
        let name: String
        let rooms: [Room]
        var photos: [ProjectPhotoAsset] { rooms.flatMap(\.photos) }
    }
    struct Room: Identifiable {
        let id: String
        let name: String
        let photos: [ProjectPhotoAsset]
    }
    static func floors(_ assets: [ProjectPhotoAsset], summaries: [String: ProjectScanSummary], organization: [String: ScanOrganization], locale: Locale, floorNames: [Int: String] = [:]) -> [Floor] {
        let groups = Dictionary(grouping: assets) { asset -> String in
            let story = summaries[asset.reference.id]?.roomDetails.first { $0.id == asset.photo.roomID }?.story
            let org = organization[asset.reference.id]
            let level = story.flatMap { org?.storyLevels?[$0] ?? (summaries[asset.reference.id]?.stories == 1 ? org?.level : nil) ?? $0 } ?? org?.level
            return (org?.buildingName ?? "") + "|" + (level.map(String.init) ?? "unknown")
        }
        return groups.map { key, photos in
            let first = photos[0], org = organization[first.reference.id]
            let story = summaries[first.reference.id]?.roomDetails.first { $0.id == first.photo.roomID }?.story
            let level = story.flatMap { org?.storyLevels?[$0] ?? (summaries[first.reference.id]?.stories == 1 ? org?.level : nil) ?? $0 } ?? org?.level
            let levelName = level.map { floorNames[$0] ?? StoryNaming.localizedName(for: $0, locale: locale) } ?? AppLanguage.text("Unassigned level", locale: locale)
            let rooms = Dictionary(grouping: photos) { $0.reference.id + ":" + ($0.photo.roomID?.uuidString ?? "unknown") }
                .map { id, values in Room(id: id, name: values[0].roomName, photos: values.sorted { ($0.photo.capturedAt ?? .distantPast) > ($1.photo.capturedAt ?? .distantPast) }) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            return Floor(id: key, name: [org?.buildingName, levelName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "), rooms: rooms)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

struct PhotoAlbumBrowser: View {
    private enum BrowserMode: String, CaseIterable {
        case allPhotos = "All photos"
        case byRoom = "By room"
        case albums = "Albums"
    }

    private struct GallerySelection: Identifiable {
        let id = UUID()
        let photos: [ProjectPhotoAsset]
        let initial: String
    }

    let assets: [ProjectPhotoAsset]
    let summaries: [String: ProjectScanSummary]
    var organization: [String: ScanOrganization] = [:]
    var floorNames: [Int: String] = [:]

    @State private var mode: BrowserMode = .allPhotos
    @State private var gallerySelection: GallerySelection?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var floors: [PhotoAlbumGrouping.Floor] {
        PhotoAlbumGrouping.floors(assets, summaries: summaries, organization: organization, locale: locale, floorNames: floorNames)
    }

    private var gridColumns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.xs), count: count)
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: DS.Spacing.l) {
            if !floors.isEmpty {
                Picker("View", selection: $mode) {
                    ForEach(BrowserMode.allCases, id: \.self) { option in
                        Text(LocalizedStringKey(option.rawValue)).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }

            if mode == .allPhotos { allPhotosContent }
            else if mode == .byRoom {
                byRoomContent
            } else {
                albumsContent
            }
        }
        .photoGalleryPresentation(item: $gallerySelection) { selection in
            ProjectPhotoGallery(assets: selection.photos, initial: selection.initial)
        }
    }

    private struct Day:Identifiable {
        var date:Date?;var photos:[ProjectPhotoAsset];var id:Date? { date }
    }
    private var days:[Day] {
        let groups = Dictionary(grouping:assets) { asset -> Date? in
            guard let date = asset.photo.capturedAt,abs(date.timeIntervalSince1970) < 100_000_000_000 else { return nil }
            return Calendar.current.dateInterval(of:.day,for:date)?.start
        }
        return groups.map { date,photos in
            Day(date:date,photos:photos.sorted {
                let a = $0.photo.capturedAt ?? .distantPast,b = $1.photo.capturedAt ?? .distantPast
                return a == b ? $0.id < $1.id : a > b
            })
        }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }
    private var allPhotosContent:some View {
        LazyVStack(alignment:.leading,spacing:DS.Spacing.l) {
            ForEach(days) { day in
                VStack(alignment:.leading,spacing:DS.Spacing.s) {
                    HStack {
                        if let date = day.date { Text(date,format:.dateTime.day().month(.wide).year()).font(.headline) }
                        else { Text("Undated photos").font(.headline) }
                        Spacer();Text(String(day.photos.count)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns:dynamicTypeSize.isAccessibilitySize ? gridColumns : [GridItem(.adaptive(minimum:96,maximum:180),spacing:2)],spacing:2) {
                        ForEach(day.photos) { photo in
                            Button { gallerySelection = .init(photos:days.flatMap(\.photos),initial:photo.id) } label: {
                                Rectangle().fill(DS.ColorToken.surfaceGrouped.color).aspectRatio(1,contentMode:.fit)
                                    .overlay { ProjectPhotoThumbnail(asset:photo,contentMode:.fill) }.clipped()
                                    .clipShape(RoundedRectangle(cornerRadius:DS.Radius.photoGrid))
                            }.buttonStyle(.plain).accessibilityLabel(photo.title)
                        }
                    }
                }
            }
        }
    }

    private var byRoomContent: some View {
        LazyVStack(alignment: .leading, spacing: DS.Spacing.xl) {
            ForEach(floors) { floor in
                VStack(alignment: .leading, spacing: DS.Spacing.m) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(floor.name)
                            .font(.title3.bold())
                        Spacer()
                        Text("\(floor.photos.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    ForEach(floor.rooms) { room in
                        VStack(alignment: .leading, spacing: DS.Spacing.s) {
                            HStack(alignment: .firstTextBaseline) {
                                Label(room.name, systemImage: "folder")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(room.photos.count)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            LazyVGrid(columns: gridColumns, spacing: DS.Spacing.xs) {
                                ForEach(room.photos) { photo in
                                    Button {
                                        gallerySelection = GallerySelection(photos: room.photos, initial: photo.id)
                                    } label: {
                                        Rectangle()
                                            .fill(DS.ColorToken.surfaceGrouped.color)
                                            .aspectRatio(1, contentMode: .fit)
                                            .overlay {
                                                ProjectPhotoThumbnail(asset: photo, contentMode: .fill)
                                            }
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.compact, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var albumsContent: some View {
        LazyVStack(alignment: .leading, spacing: DS.Spacing.l) {
            NavigationLink {
                PhotoRoomGrid(
                    photos: assets.sorted { ($0.photo.capturedAt ?? .distantPast) > ($1.photo.capturedAt ?? .distantPast) },
                    title: AppLanguage.text("Recent photos", locale: locale)
                )
            } label: {
                HStack {
                    Label("Recent photos", systemImage: "clock")
                        .font(.headline)
                    Spacer()
                    Text("\(assets.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, DS.Spacing.xs)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: DS.Spacing.m)], spacing: DS.Spacing.l) {
                ForEach(floors) { floor in
                    NavigationLink {
                        ScrollView {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: DS.Spacing.m)], spacing: DS.Spacing.l) {
                                ForEach(floor.rooms) { room in
                                    NavigationLink {
                                        PhotoRoomGrid(photos: room.photos, title: room.name)
                                    } label: {
                                        PhotoAlbumCover(title: room.name, symbol: "folder", photos: room.photos)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding()
                        }
                        .navigationTitle(floor.name)
                    } label: {
                        PhotoAlbumCover(title: floor.name, symbol: "square.stack", photos: floor.photos)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct PhotoAlbumCover: View {
    let title: String
    let symbol: String
    let photos: [ProjectPhotoAsset]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.s) {
            Rectangle()
                .fill(DS.ColorToken.surfaceGrouped.color)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let first = photos.first {
                        ProjectPhotoThumbnail(asset: first, contentMode: .fill)
                    }
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text(String(photos.count))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct PhotoRoomGrid: View {
    let photos: [ProjectPhotoAsset]
    let title: String

    @State private var selected: ProjectPhotoAsset?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.xs), count: count)
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: DS.Spacing.xs) {
                ForEach(photos) { photo in
                    Button {
                        selected = photo
                    } label: {
                        Rectangle()
                            .fill(DS.ColorToken.surfaceGrouped.color)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                ProjectPhotoThumbnail(asset: photo, contentMode: .fill)
                            }
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.compact, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DS.Spacing.s)
        }
        .navigationTitle(title)
        .photoGalleryPresentation(item: $selected) { photo in
            ProjectPhotoGallery(assets: photos, initial: photo.id)
        }
    }
}
