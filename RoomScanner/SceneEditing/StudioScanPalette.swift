#if canImport(RoomPlan)
import RoomPlan
#endif
import Foundation
import ImageIO
import CoreGraphics
import simd

/// Display colours only. Images and depth maps never enter a design document.
struct StudioScanPalette {
    enum Surface: Hashable { case wall, floor, object(UUID) }
    private var samples: [Surface: [TechnicalPoint3]] = [:]
    var isEmpty: Bool { samples.isEmpty }

    /// Keep one representative colour per frame, so a close view cannot
    /// outweigh every other viewpoint simply by occupying more pixels.
    mutating func addFrame(_ frame: [Surface: [TechnicalPoint3]]) {
        for (surface, colors) in frame {
            let valid = colors.filter { c in
                let l = c.x * 0.213 + c.y * 0.715 + c.z * 0.072
                return (0.035...0.975).contains(l) && [c.x,c.y,c.z].allSatisfy { (0...1).contains($0) }
            }
            let minimum: Int
            switch surface { case .object: minimum = 4; default: minimum = 8 }
            guard valid.count >= minimum, samples[surface] != nil || samples.count < 256 else { continue }
            if samples[surface, default: []].count >= 32 { samples[surface]?.removeFirst() }
            samples[surface, default: []].append(Self.representative(valid))
        }
    }

    private static func representative(_ colors: [TechnicalPoint3]) -> TechnicalPoint3 {
        func median(_ key: KeyPath<TechnicalPoint3,Double>) -> Double {
            let v = colors.map { $0[keyPath:key] }.sorted()
            return (v[(v.count-1)/2] + v[v.count/2]) / 2
        }
        return .init(x: median(\.x), y: median(\.y), z: median(\.z))
    }

    func color(_ surface: Surface) -> TechnicalPoint3? {
        guard let values = samples[surface], !values.isEmpty else { return nil }
        return Self.representative(values)
    }

    func apply(to document: inout SceneEditDocument) {
        guard document.source != .technical else { return }
        if let wall = color(.wall) { document.wallColor = wall }
        if let floor = color(.floor) { document.floorColor = floor }
        for i in document.objects.indices {
            let item = document.objects[i]
            guard let id = item.sourceID, item.colorSource != .user,
                  let original = item.scanReference, original.family == item.family,
                  let rgb = color(.object(id)) else { continue }
            document.objects[i].capturedColor = rgb
            document.objects[i].color = rgb
            document.objects[i].colorSource = .cameraSample
        }
    }

    mutating func fillMissing(from other: Self) {
        for (key, values) in other.samples where samples[key] == nil { samples[key] = values }
    }

    /// Use unrotated sensor pixels with the original camera pose. EXIF is
    /// display metadata. Never combine displayPose and raw scan coordinates.
    static func fromPhotos(_ photos: [SurveyPhotoImage], scans: [ScanInput]) -> Self {
        var palette = Self()
        let candidates = photos.filter { $0.photo.calibration != nil && $0.photo.frameEvidence?.tracking == .normal }
        let count = min(candidates.count, 12)
        for i in 0..<count {
            if Task.isCancelled { break }
            let image = candidates[i * candidates.count / count]
            let photo = image.photo
            guard let scan = scans.count == 1 ? scans.first : scans.first(where: { $0.id == photo.roomID }),
                  scan.surfaces.count + scan.objects.count <= 160,
                  let k = photo.calibration, (try? photo.validate()) != nil,
                  let pixels = thumbnail(image.jpegData, calibration: k) else { continue }
            var frame: [Surface:[TechnicalPoint3]] = [:]
            let objects = Set(scan.objects.map(\.id))
            let m = photo.pose
            let origin = SIMD3(Float(m[12]),Float(m[13]),Float(m[14]))
            for y in 1..<23 {
                if Task.isCancelled { return palette }
                for x in 1..<31 {
                    let u = (Double(x)+0.5)/32, v = (Double(y)+0.5)/24
                    let a = (u * Double(k.sourceWidth) - k.sourceIntrinsics[6]) / k.sourceIntrinsics[0]
                    let b = (k.sourceIntrinsics[7] - v * Double(k.sourceHeight)) / k.sourceIntrinsics[4]
                    let direction = SIMD3(Float(m[0]*a + m[4]*b - m[8]),Float(m[1]*a + m[5]*b - m[9]),Float(m[2]*a + m[6]*b - m[10]))
                    guard let hit = LiveElementInspection.select(origin:origin,direction:direction,scan:scan) else { continue }
                    let key: Surface
                    if objects.contains(hit.id) { key = .object(hit.id) }
                    else if hit.category == "wall" { key = .wall }
                    else if hit.category == "floor" { key = .floor }
                    else { continue }
                    let index = (y * 32 + x) * 4
                    frame[key,default:[]].append(.init(x:Double(pixels[index])/255,y:Double(pixels[index+1])/255,z:Double(pixels[index+2])/255))
                }
            }
            palette.addFrame(frame)
        }
        return palette
    }

    private static func thumbnail(_ data: Data, calibration k: SurveyPhotoCalibration) -> [UInt8]? {
        guard data.count <= 4*1_048_576, let source = CGImageSourceCreateWithData(data as CFData,nil),
              let info = CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
              info[kCGImagePropertyPixelWidth] as? Int == k.encodedWidth,
              info[kCGImagePropertyPixelHeight] as? Int == k.encodedHeight,
              let cg = CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:false,
                kCGImageSourceThumbnailMaxPixelSize:256] as CFDictionary),
              let space = CGColorSpace(name:CGColorSpace.sRGB),
              let context = CGContext(data:nil,width:32,height:24,bitsPerComponent:8,bytesPerRow:128,
                                      space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let bytes = context.data else { return nil }
        context.interpolationQuality = .high
        context.draw(cg,in:CGRect(x:0,y:0,width:32,height:24))
        return Array(UnsafeBufferPointer(start:bytes.assumingMemoryBound(to:UInt8.self),count:32*24*4))
    }
}

/// Temporary bridge from a completed capture to the next Studio launch.
/// A saved design is only changed through the existing editor and Undo.
@MainActor enum StudioRecentColors {
    static var latest: (id: UUID, palette: StudioScanPalette)?
}

// Read the existing Apple capture when opening Studio. These hints are
// presentation-only and are intentionally absent from saved design files.
struct StudioFurnitureShape: Equatable, Sendable {
    enum Profile: Equatable { case standard, ellipse, cornerTable, stool, swivel, armchair, sectional, chaise, shelves }
    var profile: Profile = .standard
    var arms: Bool?
    var back: Bool?

    static func read(package: URL, house: Bool) -> [UUID:Self] {
        #if canImport(RoomPlan)
        let file = house ? FileLayout.HousePackageFile.capturedStructure : FileLayout.PackageFile.capturedRoom
        guard FileManager.default.fileExists(atPath:package.appendingPathComponent(file).path),
              let data = try? RoomPackage.coordinatedRead(at:package, { root in
                  try SafePackageRead.data(root.appendingPathComponent(file),root:root)
              }) else { return [:] }
        let items: [CapturedRoom.Object]
        if house {
            guard let structure = try? RoomPackage.decoder.decode(CapturedStructure.self,from:data) else { return [:] }
            items = structure.rooms.flatMap(\.objects)
        } else {
            guard let room = try? RoomPackage.decoder.decode(CapturedRoom.self,from:data) else { return [:] }
            items = room.objects
        }
        return Dictionary(grouping:items,by: \.identifier).compactMapValues { group -> Self? in
            guard group.count == 1, let object = group.first, object.confidence != .low else { return nil }
            var shape = Self()
            switch object.category {
            case .table:
                switch object.attribute(of:TableShapeType.self) {
                case .circularElliptic: shape.profile = .ellipse
                case .lShaped: shape.profile = .cornerTable
                default: break
                }
            case .chair:
                if object.attribute(of:ChairType.self) == .stool { shape.profile = .stool }
                else if object.attribute(of:ChairType.self) == .swivel || object.attribute(of:ChairLegType.self) == .star {
                    shape.profile = .swivel
                }
                shape.arms = object.attribute(of:ChairArmType.self).map { $0 == .existing }
                shape.back = object.attribute(of:ChairBackType.self).map { $0 == .existing }
            case .sofa:
                switch object.attribute(of:SofaType.self) {
                case .singleSeat: shape.profile = .armchair
                case .lShaped: shape.profile = .sectional
                case .lShapedExtension: shape.profile = .chaise
                default: break
                }
            case .storage:
                if object.attribute(of:StorageType.self) == .shelf { shape.profile = .shelves }
            default: break
            }
            return shape == Self() ? nil : shape
        }
        #else
        return [:]
        #endif
    }
}

extension SceneEditDocument {
    mutating func applyFurnitureShapes(_ shapes: [UUID:StudioFurnitureShape]) {
        for i in objects.indices {
            guard let id = objects[i].sourceID, let shape = shapes[id],
                  objects[i].scanReference?.family == objects[i].family else { continue }
            objects[i].scanShape = shape
        }
    }
}
