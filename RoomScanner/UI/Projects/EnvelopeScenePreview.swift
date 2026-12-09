import SwiftUI
import SceneKit

/// Observed polygon boundaries only; no inferred roof is added to fill gaps.
struct EnvelopeScenePreview:View {
    let envelope:ArchitecturalEnvelope
    @Environment(\.colorScheme) private var colorScheme
    private var scene:SCNScene {
        let scene = SCNScene()
        scene.background.contents = colorScheme == .dark ? PlatformColor.black : PlatformColor.white
        var all:[SCNVector3] = []
        for face in envelope.faces {
            let vertices = face.vertices.map { SCNVector3($0.x,$0.y,$0.z) };all += vertices
            guard vertices.count >= 3 else { continue }
            for i in vertices.indices {
                let a = vertices[i],b = vertices[(i+1)%vertices.count]
                let source = SCNGeometrySource(vertices:[a,b])
                let element = SCNGeometryElement(indices:[Int32(0),1],primitiveType:.line)
                let geometry = SCNGeometry(sources:[source],elements:[element])
                let material = SCNMaterial();material.lightingModel = .constant
                material.diffuse.contents = face.inferred ? PlatformColor.orange : colorScheme == .dark ? PlatformColor.white : PlatformColor.black
                geometry.materials = [material];scene.rootNode.addChildNode(SCNNode(geometry:geometry))
            }
        }
        let camera = SCNNode();camera.camera = SCNCamera();camera.camera?.usesOrthographicProjection = true
        if !all.isEmpty {
            let minX=all.map(\.x).min()!,maxX=all.map(\.x).max()!,minY=all.map(\.y).min()!,maxY=all.map(\.y).max()!,minZ=all.map(\.z).min()!,maxZ=all.map(\.z).max()!
            let center = SCNVector3((minX+maxX)/2,(minY+maxY)/2,(minZ+maxZ)/2)
            let span = max(maxX-minX,max(maxY-minY,maxZ-minZ))
            camera.position = SCNVector3(center.x+span,center.y+span,center.z+span)
            camera.look(at:center);camera.camera?.orthographicScale = Double(max(1,span))*1.4
        } else { camera.position = SCNVector3(4,4,4);camera.look(at:SCNVector3Zero) }
        scene.rootNode.addChildNode(camera)
        return scene
    }
    var body:some View {
        SceneView(scene:scene,options:[.allowsCameraControl,.autoenablesDefaultLighting])
            .frame(height:300).accessibilityLabel("Observed interior architectural face outlines")
    }
}
