import SwiftUI

extension View {
    @ViewBuilder func scanWorkspaceFocus() -> some View {
        #if os(iOS)
        self.background(AnimatedTabBarFocus().frame(width:0,height:0))
        #else
        self
        #endif
    }
}

/// Shared presentation only. Details retain their own loading, package and viewer.
enum ScanDetailTab: Hashable { case plan, viewer, measures, photos }

struct ScanDetailTabPicker: View {
    @Binding var selection: ScanDetailTab
    var body: some View {
        Picker("Model view",selection:$selection) {
            Text("detail.tab.plan").tag(ScanDetailTab.plan)
            Text("detail.tab.viewer").tag(ScanDetailTab.viewer)
            Text("detail.tab.measures").tag(ScanDetailTab.measures)
            Text("detail.tab.photos").tag(ScanDetailTab.photos)
        }.pickerStyle(.segmented)
    }
}

struct ScanDetailToolbar: ToolbarContent {
    let ready: Bool
    let export: () -> Void
    let design: () -> Void
    let rename: () -> Void
    var radiators: (() -> Void)? = nil
    var adjustPlan:(() -> Void)? = nil
    var observedRecoveryApplied:Bool? = nil
    var toggleObservedRecovery:(() -> Void)? = nil
    var body: some ToolbarContent {
        ToolbarItem(placement:.primaryAction) {
            Button(action:export) { Label("detail.export",systemImage:"square.and.arrow.up") }
                .disabled(!ready)
                #if os(iOS)
                .keyboardShortcut("e",modifiers:.command)
                #endif
        }
        ToolbarItem(placement:.primaryAction) {
            Menu {
                if let adjustPlan { Button("Adjust Plan",systemImage:"slider.horizontal.3",action:adjustPlan).disabled(!ready) }
                Button(action:design) { Label("Open in Design",systemImage:"square.stack.3d.up") }.disabled(!ready)
                if let radiators { Button(action:radiators) { Label("Radiators",systemImage:"radiator") }.disabled(!ready) }
                if let applied = observedRecoveryApplied,let toggleObservedRecovery {
                    Button(action:toggleObservedRecovery) {
                        Label(AppLanguage.text(applied ? "Use processed result only" : "Include recorded partitions"),systemImage:"square.split.2x1")
                    }
                }
                Button(action:rename) { Label("detail.rename",systemImage:"pencil") }
            } label: { Label("Options",systemImage:"ellipsis.circle") }
        }
    }
}

#if os(macOS)
struct ScanDetailKeyboardShortcuts: View {
    @Binding var selection: ScanDetailTab
    var body: some View {
        Group {
            Button("") { selection = .plan }.keyboardShortcut("1",modifiers:.command)
            Button("") { selection = .viewer }.keyboardShortcut("2",modifiers:.command)
            Button("") { selection = .measures }.keyboardShortcut("3",modifiers:.command)
            Button("") { selection = .photos }.keyboardShortcut("4",modifiers:.command)
        }
    }
}
#endif

#if os(iOS)
private struct AnimatedTabBarFocus:UIViewControllerRepresentable {
    func makeUIViewController(context:Context) -> Controller { Controller() }
    func updateUIViewController(_ controller:Controller,context:Context) {}
    final class Controller:UIViewController {
        override func viewWillAppear(_ animated:Bool) {
            super.viewWillAppear(animated)
            tabBarController?.tabBar.transform = .identity
            tabBarController?.setTabBarHidden(true,animated:!UIAccessibility.isReduceMotionEnabled)
        }
        override func viewWillDisappear(_ animated:Bool) {
            super.viewWillDisappear(animated)
            tabBarController?.setTabBarHidden(false,animated:!UIAccessibility.isReduceMotionEnabled)
        }
    }
}
#endif
