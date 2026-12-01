import SwiftUI

/// Available offline so the policy remains accessible without a website or sign-in.
struct AppPrivacyPolicyView:View {
    var body:some View {
        List {
            Section("Your scans and projects") {
                Text("Room geometry, photos, voice notes, project details and Studio edits are stored in your selected library. The app does not sell this content or use it for advertising or tracking.")
            }
            Section("iCloud and sharing") {
                Text("If you enable iCloud, your selected library is stored in your Apple iCloud account. Exports and files you share are sent to the recipients or services you choose. Their own privacy policies apply.")
            }
            Section("Camera and microphone") {
                Text("Camera access supports scanning and survey photos. Microphone access is used when you record a voice note. You can change permissions in iPhone or iPad Settings.")
            }
            if !BuildDistribution.isAppStore {
                Section("Optional connections") {
                    Text("Optional Google connections require your explicit action. Selected images and account information may be sent to the configured service. Do not send sensitive content without reviewing that service's privacy policy.")
                }
            }
            Section("Deletion and copies") {
                Text("Projects moved to the Bin can be restored for five days in Settings → Storage → Bin. Expired items are permanently deleted when cleanup can run. Shared exports, other libraries, device backups, iCloud recovery copies and files held by recipients may remain. Export a backup before uninstalling.")
            }
            Section("Support") {
                Text("If you email support, your email address and the information you choose to include are used to answer your request. Do not include private scan files unless needed for your support request.")
                Link(BuildDistribution.supportEmail,destination:BuildDistribution.supportURL)
                Text("Policy updated: 1 December 2026").font(.caption).foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(DS.ColorToken.surfaceGrouped.color)
        .foregroundStyle(DS.ColorToken.textPrimary.color)
        .navigationTitle("Privacy policy")
        .dsAppTheme()
    }
}

struct OpenSourceNoticesView:View {
    private var notices:String {
        guard let url = Bundle.main.url(forResource:"ThirdPartyNotices",withExtension:"txt"),
              let text = try? String(contentsOf:url,encoding:.utf8) else { return "" }
        return text
    }
    var body:some View {
        ScrollView {
            Text(verbatim:notices)
                .font(.caption)
                .foregroundStyle(DS.ColorToken.textPrimary.color)
                .textSelection(.enabled)
                .frame(maxWidth:.infinity,alignment:.leading)
                .padding(DS.Spacing.l)
                .background(DS.ColorToken.card.color,in:RoundedRectangle(cornerRadius:DS.Radius.card))
                .padding(DS.Spacing.l)
        }
        .background(DS.ColorToken.surfaceGrouped.color)
        .navigationTitle("Open-source notices")
        .dsAppTheme()
    }
}
