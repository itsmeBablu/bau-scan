import SwiftUI

struct ScanTipsView:View {
    var body:some View {
        List {
            Section("Element details") {
                Label("Double-tap a detected element to show its current scan dimensions.",systemImage:"hand.tap")
                Text("Double-tap it again to refresh the details from the current scan. This does not save a field measurement or change geometry.")
                Text("The compact details stay open until you close them, select another element or move away from that element.")
            }
            Section("Scanning instructions") {
                Text("Walk slowly and steadily.")
                Text("Maintain a distance of 1.5–2 m where possible.")
                Text("Scan each wall from floor to ceiling.")
                Text("Gently tilt your phone up and down.")
                Text("Scan all corners carefully.")
                Text("Capture complete door and window frames.")
                Text("Avoid sudden movements and fast turns.")
                Text("Ensure good room lighting.")
                Text("Revisit areas where scan outlines appear misaligned.")
                Text("In small rooms, scan from different angles.")
                Text("Return to your starting position before finishing.")
                Text("After covering a room, take photos, notes and voice notes before moving on.")
                Text("Move slowly through doorways to the next room.")
            }
            Section("Measurements and review") {
                Text("Available dimensions come from the scan automatically. Entering laser or manual values later is optional.")
                Text("Single-sided wall observations do not establish wall thickness. Unknown or assumed thickness is not a measured value.")
                Text("Green indicates a completed room loop, not verified measurement accuracy. Review the saved plan before relying on its measurements.")
                Text("For a continuous House scan, use Finish once after covering the home. A room does not require a separate Finish.")
            }
        }.scrollContentBackground(.hidden)
            .background(DS.ColorToken.surfaceGrouped.color)
            .foregroundStyle(DS.ColorToken.textPrimary.color)
            .navigationTitle("Tips")
    }
}
