import XCTest
@testable import RoomScanner

final class ProjectBinTests:XCTestCase {
    private func fixture(_ root:URL,count:Int = 1) throws -> ProjectIndex {
        let refs = (0..<count).map { _ in ProjectReference(kind:.room,itemID:UUID(),library:"local") }
        let index = ProjectIndex(projects:[RenovationProject(name:"Keep survey",references:refs)])
        try ProjectIndexStore.write(index,root:root)
        for ref in refs {
            let package = root.appendingPathComponent(ProjectPayload.path(ref))
            try FileManager.default.createDirectory(at:package,withIntermediateDirectories:true)
            try Data("original".utf8).write(to:package.appendingPathComponent("data"))
        }
        return index
    }
    func testMoveRestoreAndFiveDayExpiry() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let index = try fixture(root),roots = ["local":root],now = Date(timeIntervalSince1970:100)
        let id = try ProjectBinStore.move(index:index,roots:roots,root:root,now:now)
        XCTAssertTrue(try ProjectIndexStore.read(root:root).projects.isEmpty)
        XCTAssertEqual(try ProjectBinStore.list(root:root,roots:roots).first?.expiresAt,now.addingTimeInterval(432_000))
        try ProjectBinStore.purgeExpired(root:root,roots:roots,now:now.addingTimeInterval(431_999))
        try ProjectBinStore.restore(id,root:root,roots:roots,now:now.addingTimeInterval(431_999))
        XCTAssertEqual(try ProjectIndexStore.read(root:root),index)
        let package = root.appendingPathComponent(ProjectPayload.path(index.projects[0].references[0]))
        XCTAssertEqual(try Data(contentsOf:package.appendingPathComponent("data")),Data("original".utf8))
        _ = try ProjectBinStore.move(index:index,roots:roots,root:root,now:now)
        try ProjectBinStore.purgeExpired(root:root,roots:roots,now:now.addingTimeInterval(432_000))
        XCTAssertTrue(try ProjectBinStore.list(root:root,roots:roots).isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath:package.path))
    }
    func testFailedSecondMoveRecoversWithoutLosingCatalogueOrFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let index = try fixture(root,count:2),roots = ["local":root]
        var calls = 0
        XCTAssertThrowsError(try ProjectBinStore.move(index:index,roots:roots,root:root,rename:{ from,to in
            calls += 1; if calls == 2 { throw CocoaError(.fileWriteNoPermission) }
            try FileManager.default.moveItem(at:from,to:to)
        }))
        XCTAssertEqual(try ProjectIndexStore.read(root:root),index)
        XCTAssertTrue(try ProjectBinStore.list(root:root,roots:roots).isEmpty)
        for ref in index.projects[0].references {
            XCTAssertEqual(try Data(contentsOf:root.appendingPathComponent(ProjectPayload.path(ref)).appendingPathComponent("data")),Data("original".utf8))
        }
    }
    func testRestoreCollisionKeepsBothCopiesAndJournal() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let index = try fixture(root),roots = ["local":root]
        let id = try ProjectBinStore.move(index:index,roots:roots,root:root)
        let target = root.appendingPathComponent(ProjectPayload.path(index.projects[0].references[0]))
        try FileManager.default.createDirectory(at:target,withIntermediateDirectories:true)
        try Data("new".utf8).write(to:target.appendingPathComponent("data"))
        XCTAssertThrowsError(try ProjectBinStore.restore(id,root:root,roots:roots))
        XCTAssertEqual(try Data(contentsOf:target.appendingPathComponent("data")),Data("new".utf8))
        XCTAssertEqual(try ProjectBinStore.list(root:root,roots:roots).map(\.id),[id])
    }
}
