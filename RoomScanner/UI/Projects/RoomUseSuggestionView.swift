import SwiftUI

struct RoomUseSuggestionView:View {
    @Binding var floor:ProjectLayoutRevision.Floor
    @Environment(\.locale) private var locale
    var body:some View {
        List {
            Section {
                Text("Room-use suggestions are based on observed furniture and geometry. Confirm the actual use; no suggestion certifies occupancy or building compliance.").font(.caption)
                Text("Choosing a name changes only this layout draft. Accept retains it; Undo restores the previous revision.").font(.caption)
            }
            ForEach(floor.house.allRooms) { room in
                Section(room.name) {
                    let suggestions = RoomUseSuggestions.suggest(room)
                    if suggestions.isEmpty { Text("Insufficient evidence to suggest a commercial room use.").font(.caption) }
                    ForEach(suggestions) { suggestion in
                        VStack(alignment:.leading) {
                            Text(AppLanguage.text(suggestion.use.titleKey,locale:locale)).font(.headline)
                            Text(AppLanguage.text(suggestion.reason,locale:locale)).font(.caption)
                            Button("Use suggested room name") { rename(room.id,suggestion.use) }
                        }
                    }
                }
            }
        }.navigationTitle("Commercial room suggestions")
    }
    private func rename(_ id:UUID,_ use:RoomUseSuggestions.Use) {
        let base = AppLanguage.text(use.titleKey,locale:locale)
        let others = Set(floor.house.allRooms.filter {$0.id != id}.map(\.name))
        var name = base,index = 2
        while others.contains(name) { name = base+" "+String(index);index += 1 }
        for si in floor.house.stories.indices { for ri in floor.house.stories[si].rooms.indices where floor.house.stories[si].rooms[ri].id == id {
            floor.house.stories[si].rooms[ri].name = name
        } }
    }
}
