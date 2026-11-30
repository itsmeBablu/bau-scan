import XCTest
@testable import RoomScanner

final class RetiredDemoRemovalTests:XCTestCase {
    func testRetiresMarkedVillaIncludingArtifactsButKeepsNormalProjectWithSameName() throws {
        let fm = FileManager.default,root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:root) }
        let ref = ProjectReference(kind:.house,itemID:UUID(),library:"local")
        var demo = RenovationProject(name:"Renamed example",references:[ref,ref.designReference])
        var details = ProjectDetails(); details.demoIdentifier = "three-floor-villa-v1"; demo.details = details
        let keep = RenovationProject(name:"Demo villa")
        let index = ProjectIndex(projects:[demo,keep]); try ProjectIndexStore.write(index,root:root)
        let files = try ProjectPrivacyStore.deletionTargets(index:index,roots:["local":root],catalogueRoot:root,projectID:demo.id)
        for url in files { try fm.createDirectory(at:url,withIntermediateDirectories:true); try Data("example".utf8).write(to:url.appendingPathComponent("marker")) }
        let keepFolder = root.appendingPathComponent("Projects/\(keep.id.uuidString)")
        try fm.createDirectory(at:keepFolder,withIntermediateDirectories:true)
        try RetiredDemoRemoval.remove(root:root,roots:["local":root])
        XCTAssertEqual(try ProjectIndexStore.read(root:root).projects,[keep])
        XCTAssertTrue(fm.fileExists(atPath:keepFolder.path))
        XCTAssertTrue(files.allSatisfy { !fm.fileExists(atPath:$0.path) })
        try RetiredDemoRemoval.remove(root:root,roots:["local":root])
        XCTAssertEqual(try ProjectIndexStore.read(root:root).projects,[keep])
    }
    func testRetirementPreservesSourceUsedByNormalDesignAndFailsSafelyForOfflineLibrary() throws {
        let fm = FileManager.default,root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:root) }
        let ref = ProjectReference(kind:.house,itemID:UUID(),library:"local")
        var demo = RenovationProject(name:"Example",references:[ref]);var details = ProjectDetails();details.demoIdentifier = "three-floor-villa-v1";demo.details = details
        let keep = RenovationProject(name:"My design",references:[ref.designReference])
        let index = ProjectIndex(projects:[demo,keep]);try ProjectIndexStore.write(index,root:root)
        let package = root.appendingPathComponent("Houses/\(ref.itemID.uuidString).housescan")
        try fm.createDirectory(at:package,withIntermediateDirectories:true)
        XCTAssertThrowsError(try RetiredDemoRemoval.remove(root:root,roots:[:]))
        XCTAssertEqual(try ProjectIndexStore.read(root:root),index)
        try RetiredDemoRemoval.remove(root:root,roots:["local":root])
        XCTAssertTrue(fm.fileExists(atPath:package.path))
        XCTAssertEqual(try ProjectIndexStore.read(root:root).projects,[keep])
    }
    func testGermanCapturePhasesAreLocalizedWithoutChangingPersistedValues() {
        let de = Locale(identifier:"de")
        XCTAssertEqual(TechnicalCaptureState.Phase.alignmentRequired.rawValue,"alignmentRequired")
        XCTAssertEqual(AppLanguage.text("Design saved",locale:de),"Entwurf gespeichert")
        XCTAssertEqual(AppLanguage.text("Scan Technik room",locale:de),"Technikraum scannen")
        XCTAssertEqual(TechnicalCaptureState.Phase.idle.displayName(locale:de),"Bereit zum Scannen")
        XCTAssertEqual(TechnicalCaptureState.Phase.capturing.displayName(locale:de),"Scan läuft")
        XCTAssertNotEqual(TechnicalCaptureState.Phase.alignmentRequired.displayName(locale:de),"Alignment verification required")
    }
}
