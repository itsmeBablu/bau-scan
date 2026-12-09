import Foundation

/// Capture proposals are independent of accepted revisions and native packages.
/// Independent sessions are never silently placed into a shared coordinate frame.
enum ProjectLayoutDraftStore {
    private static func file(root:URL,projectID:UUID) -> URL {
        ProjectLayoutStore.url(root:root,projectID:projectID).deletingLastPathComponent().appendingPathComponent("layout-capture-drafts.json")
    }
    static func read(root:URL,projectID:UUID) throws -> [ProjectLayoutRevision.Floor] {
        let url = file(root:root,projectID:projectID)
        try ProjectLayoutStore.validatePath(url,root:root)
        guard FileManager.default.fileExists(atPath:url.path) else { return [] }
        return try RoomPackage.coordinatedRead(at:url) { try decode($0,projectID:projectID) }
    }
    private static func decode(_ url:URL,projectID:UUID) throws -> [ProjectLayoutRevision.Floor] {
        guard FileManager.default.fileExists(atPath:url.path) else { return [] }
        let info = try url.resourceValues(forKeys:[.isSymbolicLinkKey,.isRegularFileKey,.fileSizeKey])
        guard info.isSymbolicLink != true,info.isRegularFile == true,(info.fileSize ?? Int.max) <= 64*1_048_576 else { throw ProjectLayoutStore.Failure.invalid }
        let revision = try JSONDecoder().decode(ProjectLayoutRevision.self,from:Data(contentsOf:url))
        try revision.validate()
        guard revision.projectID == projectID else { throw ProjectLayoutStore.Failure.invalid }
        return revision.floors
    }
    /// Idempotent capture completion: a retry does not regenerate proposal IDs
    /// or replace edits. Multi-storey observations keep distinct floor datums.
    static func propose(house:House,reference:ProjectReference,root:URL,projectID:UUID,scans:[ScanInput] = []) throws {
        var proposedHouse = house
        var evidence:CaptureFloorSeparation.Evidence?
        // Only replace the draft interpretation when a single source scan
        // explicitly supports multiple floor planes. Original packages stay.
        if scans.count == 1,house.stories.count == 1,let scan = scans.first {
            let separation = CaptureFloorSeparation.propose(scan,name:house.name)
            if let separated = separation.house {
                proposedHouse = separated
                evidence = .init(sourceCaptureID:scan.id,unassignedElementIDs:separation.unresolved)
            }
        }
        let url = file(root:root,projectID:projectID)
        try ProjectLayoutStore.validatePath(url,root:root)
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        try RoomPackage.coordinatedWrite(at:url,options:.forMerging) { target in
            try ProjectLayoutStore.validatePath(target,root:root)
            var floors = try decode(target,projectID:projectID)
            guard !floors.contains(where:{ $0.sources.contains(reference) }) else { return }
            for story in proposedHouse.stories {
                let id = UUID()
                let local = House(id:house.id,name:house.name,stories:[story])
                // Keep observed placement/dimensions. Cleanup remains a reviewable
                // Adjust Plan proposal; it never replaces original scan geometry.
                floors.append(.init(id:id,name:house.name+" — "+String(story.index),order:story.index,elevation:story.floorElevation,house:local,sources:[reference],floorSeparation:evidence))
            }
            let revision = ProjectLayoutRevision(projectID:projectID,revision:1,floors:floors,unresolved:[])
            try revision.validate()
            let encoder = JSONEncoder();encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(revision)
            guard data.count <= 64*1_048_576 else { throw ProjectLayoutStore.Failure.invalid }
            try data.write(to:target,options:.atomic)
        }
    }
}
