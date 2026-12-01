import Foundation

enum ProjectReceiptStore {
    struct Receipt:Codable { let transferID:UUID; let projectID:UUID; let receivedAt:Date }
    static func url(root:URL,id:UUID) -> URL { root.appendingPathComponent("Projects/\(id.uuidString)/received.json") }
    static func read(root:URL,id:UUID) throws -> Receipt? {
        let file = try ProjectPayload.checked("Projects/\(id.uuidString)/received.json",root:root)
        guard FileManager.default.fileExists(atPath:file.path) else { return nil }
        let data = try SafePackageRead.data(file,root:file.deletingLastPathComponent(),maximum:4096,preflight:false)
        let value = try JSONDecoder().decode(Receipt.self,from:data)
        guard value.projectID == id,value.receivedAt.timeIntervalSince1970.isFinite else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }
}
