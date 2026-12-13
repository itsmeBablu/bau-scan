import SwiftUI
import SceneKit

/// Studio presentation of the accepted model, using the exact same polygon
/// geometry and floor elevations as project USDC. No copy into a legacy design.
struct ProjectBuildingModelView:View {
    let revision:ProjectLayoutRevision
    @State private var scene:SCNScene?
    @State private var error:String?
    @Environment(\.colorScheme) private var colorScheme
    var body:some View {
        VStack(spacing:DS.Spacing.s) {
            if let scene {
                SceneView(scene:scene,options:[.allowsCameraControl,.autoenablesDefaultLighting])
            } else if let error { Text(error).font(.callout).padding() }
            else { ProgressView() }
            Text("Accepted building model · original scans retained").font(.caption).foregroundStyle(.secondary)
            if revision.floors.contains(where:{$0.elevation == nil}) {
                Text("Some floor elevations are unknown. Their relative building height needs review.").font(.caption).foregroundStyle(DS.ColorToken.warning.color)
            }
        }
        .navigationTitle("Building 3D model")
        .task(id:revision.revision) {
            do {
                let result = try ProjectUSDCExporter.makeScene(revision)
                guard !Task.isCancelled else { return }
                result.background.contents = colorScheme == .dark ? PlatformColor.black : PlatformColor.white
                let bounds = result.rootNode.boundingBox
                let low = bounds.min,high = bounds.max
                let center = SCNVector3((low.x+high.x)/2,(low.y+high.y)/2,(low.z+high.z)/2)
                let span = max(1,max(high.x-low.x,max(high.y-low.y,high.z-low.z)))
                let camera = SCNNode();camera.camera = SCNCamera();camera.camera?.usesOrthographicProjection = true
                camera.camera?.orthographicScale = Double(span)*1.5
                camera.position = SCNVector3(center.x+span,center.y+span,center.z+span);camera.look(at:center)
                result.rootNode.addChildNode(camera)
                result.rootNode.enumerateChildNodes { node,_ in
                    for material in node.geometry?.materials ?? [] { material.isDoubleSided = true }
                    if node.geometry != nil,node.geometry?.materials.isEmpty == true {
                        let material = SCNMaterial();material.diffuse.contents = PlatformColor.gray;material.isDoubleSided = true
                        node.geometry?.materials = [material]
                    }
                }
                scene = result;error = nil
            } catch { self.error = error.localizedDescription }
        }
        .onChange(of:colorScheme) { _,value in scene?.background.contents = value == .dark ? PlatformColor.black : PlatformColor.white }
    }
}

struct AcceptedProjectBuildingView:View {
    let root:URL
    let projectID:UUID
    @State private var revision:ProjectLayoutRevision?
    @State private var loaded = false
    @State private var error:String?
    var body:some View {
        Group {
            if let revision { ProjectBuildingModelView(revision:revision) }
            else if let error { Text(error).padding() }
            else if loaded { Text("Accept a project layout to view its complete building model.").padding() }
            else { ProgressView() }
        }.navigationTitle("Building 3D model")
            .task {
                do {
                    let value = try await BackgroundWork.run { try ProjectLayoutStore.read(root:root,projectID:projectID)?.current }
                    guard !Task.isCancelled else { return };revision = value;loaded = true
                } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
            }
    }
}
