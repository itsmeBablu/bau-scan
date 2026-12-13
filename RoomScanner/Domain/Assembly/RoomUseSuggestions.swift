import Foundation

/// Possible commercial uses from observed furnishings/geometry. No room is
/// created or renamed by this engine; it does not certify occupancy or compliance.
enum RoomUseSuggestions {
    enum Use:String,CaseIterable { case office,meeting,classroom,kitchenette,restroom,storage,circulation
        var titleKey:String {
            switch self {
            case .office:return "Office"
            case .meeting:return "Meeting room"
            case .classroom:return "Classroom or training room"
            case .kitchenette:return "Kitchenette"
            case .restroom:return "Restroom"
            case .storage:return "Storage room"
            case .circulation:return "Corridor or circulation"
            }
        }
    }
    struct Suggestion:Identifiable,Equatable { var use:Use;var evidenceIDs:[UUID];var reason:String;var id:Use { use } }
    static func suggest(_ room:FloorPlan) -> [Suggestion] {
        guard room.objects.count <= 2000,room.floorPolygon.count <= 256 else { return [] }
        let objects = room.objects.filter { $0.confidence >= .medium }
        func items(_ categories:Set<String>) -> [PlacedObject] { objects.filter { categories.contains($0.category.lowercased()) } }
        let tables = items(["table","desk"]),chairs = items(["chair"]),storage = items(["storage","shelf","cabinet"])
        let domestic = !items(["bed","sofa"]).isEmpty
        var result:[Suggestion] = []
        func add(_ use:Use,_ evidence:[PlacedObject],_ reason:String) {
            result.append(.init(use:use,evidenceIDs:evidence.map(\.id).sorted {$0.uuidString < $1.uuidString},reason:reason))
        }
        let toilets = items(["toilet","urinal"]),kitchen = items(["stove","oven","refrigerator","dishwasher"])
        if !toilets.isEmpty { add(.restroom,toilets+items(["sink"]),"Sanitary fixtures support a restroom suggestion; confirm the actual use.") }
        if !kitchen.isEmpty && !domestic { add(.kitchenette,kitchen+items(["sink"]),"Kitchen equipment was observed; commercial or domestic use needs confirmation.") }
        if !domestic && kitchen.isEmpty && toilets.isEmpty {
            if (1...6).contains(tables.count) && (1...6).contains(chairs.count) { add(.office,tables+chairs,"Tables and seating may be workstations; confirm office use.") }
            if (1...3).contains(tables.count) && chairs.count >= 4 { add(.meeting,tables+chairs,"Shared tables and several seats may indicate a meeting room.") }
            if tables.count >= 3 && chairs.count >= 8 { add(.classroom,tables+chairs,"Several tables and many seats may indicate a classroom or training room.") }
            if storage.count >= 3 && tables.isEmpty { add(.storage,storage,"Several storage units were observed; contents and room use are unknown.") }
            if objects.isEmpty,room.floorOutlineSource != .boundsEstimate,room.openings.filter({$0.kind == .door}).count >= 2 {
                let bounds = Rect2D.bounding(room.floorPolygon),short = min(bounds.width,bounds.height),long = max(bounds.width,bounds.height)
                if short >= 0.6,short <= 2.5,long/short >= 3,Polygon2D.area(room.floorPolygon) >= bounds.width*bounds.height*0.8 {
                    add(.circulation,[],"An elongated clear boundary with multiple doors may be circulation space.")
                }
            }
        }
        return result
    }
}
