#if canImport(RoomPlan)
import SwiftUI
import RoomPlan
import ARKit

/// Hosts the original native RoomCaptureView, including coaching and furniture.
struct RoomCaptureViewRepresentable: UIViewControllerRepresentable {
    let coordinator: ScanCoordinator

    func makeUIViewController(context: Context) -> CaptureHostController {
        CaptureHostController(coordinator: coordinator)
    }
    func updateUIViewController(_ controller: CaptureHostController, context: Context) {}

    static func dismantleUIViewController(_ controller: CaptureHostController, coordinator: ()) {
        controller.scanner.stop()
    }
}

/// Start native capture after UIKit has sized and displayed the camera view, rather than
/// during the earlier SwiftUI appearance callback or a button's state mutation.
final class CaptureHostController: UIViewController,UIGestureRecognizerDelegate {
    let scanner: ScanCoordinator
    private let selectionLayer = CAShapeLayer()
    private var displayLink:CADisplayLink?
    private var displayTarget:SelectionDisplayTarget?
    private final class SelectionDisplayTarget:NSObject {
        weak var owner:CaptureHostController?
        @objc func tick(_ link:CADisplayLink) { owner?.drawSelection() }
    }

    init(coordinator: ScanCoordinator) {
        scanner = coordinator
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        let container = UIView()
        container.backgroundColor = .black
        let camera = scanner.captureView
        camera.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(camera)
        let doubleTap = UITapGestureRecognizer(target:self,action:#selector(inspect(_:)))
        doubleTap.numberOfTapsRequired = 2;doubleTap.cancelsTouchesInView = false
        doubleTap.delaysTouchesBegan = false;doubleTap.delaysTouchesEnded = false
        doubleTap.delegate = self;camera.addGestureRecognizer(doubleTap)
        selectionLayer.fillColor = UIColor.clear.cgColor;selectionLayer.lineWidth = 1.5
        selectionLayer.actions = ["path":NSNull(),"strokeColor":NSNull(),"bounds":NSNull(),"position":NSNull()]
        container.layer.addSublayer(selectionLayer)
        NSLayoutConstraint.activate([
            camera.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            camera.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            camera.topAnchor.constraint(equalTo: container.topAnchor),
            camera.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        view = container
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        scanner.start()
        let target = SelectionDisplayTarget();target.owner = self;displayTarget = target
        let link = CADisplayLink(target:target,selector:#selector(SelectionDisplayTarget.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum:30,maximum:60,preferred:60)
        displayLink = link;link.add(to:.main,forMode:.common)
    }
    override func viewDidDisappear(_ animated:Bool) {
        super.viewDidDisappear(animated);displayLink?.invalidate();displayLink = nil;displayTarget = nil
    }
    func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldReceive touch:UITouch) -> Bool {
        scanner.state == .scanning && !(touch.view is UIControl)
    }
    func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldRecognizeSimultaneouslyWith otherGestureRecognizer:UIGestureRecognizer) -> Bool { true }
    @objc private func inspect(_ gesture:UITapGestureRecognizer) {
        guard gesture.state == .ended else { return }
        scanner.inspect(at:gesture.location(in:scanner.captureView),size:scanner.captureView.bounds.size,orientation:view.window?.windowScene?.interfaceOrientation ?? .portrait)
    }
    private var selectionOutsideSince:CFTimeInterval?
    private var selectionIdentity:UUID?
    private func drawSelection() {
        guard let element = scanner.inspectedElement,let frame = scanner.arSession.currentFrame else {
            selectionLayer.path = nil;selectionOutsideSince = nil;selectionIdentity = nil;return
        }
        if selectionIdentity != element.id { selectionIdentity = element.id;selectionOutsideSince = nil }
        guard frame.camera.trackingState == .normal else { selectionLayer.path = nil;selectionOutsideSince = nil;return }
        let orientation = view.window?.windowScene?.interfaceOrientation ?? .portrait
        let inverse = frame.camera.transform.inverse,path = UIBezierPath()
        let projected = element.corners.compactMap { point -> Point2D? in
            guard (inverse*SIMD4(point,1)).z < -0.02 else { return nil }
            let p = frame.camera.projectPoint(point,orientation:orientation,viewportSize:view.bounds.size)
            return p.x.isFinite && p.y.isFinite ? .init(x:p.x,y:p.y) : nil
        }
        let position = frame.camera.transform.columns.3
        let visible = element.remainsInView(camera:SIMD3(position.x,position.y,position.z),projected:projected,viewport:.init(minX:0,minY:0,maxX:view.bounds.width,maxY:view.bounds.height))
        if visible { selectionOutsideSince = nil }
        else {
            let now = ProcessInfo.processInfo.systemUptime
            if let since = selectionOutsideSince,now-since >= 0.6 { scanner.clearInspection();selectionLayer.path = nil;return }
            if selectionOutsideSince == nil { selectionOutsideSince = now }
        }
        for (start,end) in element.edges {
            guard (inverse*SIMD4(start,1)).z < -0.02,(inverse*SIMD4(end,1)).z < -0.02 else { continue }
            let a = frame.camera.projectPoint(start,orientation:orientation,viewportSize:view.bounds.size)
            let b = frame.camera.projectPoint(end,orientation:orientation,viewportSize:view.bounds.size)
            guard a.x.isFinite,a.y.isFinite,b.x.isFinite,b.y.isFinite else { continue }
            path.move(to:a);path.addLine(to:b)
        }
        selectionLayer.frame = view.bounds
        selectionLayer.strokeColor = (scanner.loopCompleted ? UIColor.systemGreen : UIColor.systemOrange).cgColor
        selectionLayer.path = path.cgPath
    }
}
#endif
