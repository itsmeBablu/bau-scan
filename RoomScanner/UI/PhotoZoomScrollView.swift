#if os(iOS)
import SwiftUI
import UIKit

/// Native zooming keeps a fitted photo's pan recognizer out of the parent pager.
/// Source orientation/decoding remains owned by PhotoImageProcessor.
struct PhotoZoomScrollView:UIViewRepresentable {
    let image:CGImage
    var active = true
    var onSingleTap:(() -> Void)?
    var onZoomChanged:((Bool) -> Void)?
    var onSwipeDown:(() -> Void)?
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context:Context) -> ZoomScrollView {
        let view = ZoomScrollView()
        view.minimumZoomScale = 1;view.maximumZoomScale = 6
        view.showsHorizontalScrollIndicator = false;view.showsVerticalScrollIndicator = false
        view.contentInsetAdjustmentBehavior = .never
        view.bouncesZoom = true;view.isDirectionalLockEnabled = true
        view.backgroundColor = .clear;view.delegate = context.coordinator
        view.panGestureRecognizer.isEnabled = false
        view.imageView.contentMode = .scaleAspectFit
        view.imageView.isAccessibilityElement = true
        view.imageView.accessibilityLabel = AppLanguage.text("Photo")
        view.imageView.accessibilityTraits = .image
        context.coordinator.view = view
        let double = UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.doubleTap(_:)));double.numberOfTapsRequired = 2
        let single = UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.singleTap));single.require(toFail:double)
        view.addGestureRecognizer(double);view.addGestureRecognizer(single)
        let dismissPan = UIPanGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.dismissPan(_:)))
        dismissPan.maximumNumberOfTouches = 1;dismissPan.delegate = context.coordinator
        context.coordinator.dismissGesture = dismissPan;view.addGestureRecognizer(dismissPan)
        view.imageView.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name:AppLanguage.text("Zoom in"),target:context.coordinator,selector:#selector(Coordinator.zoomIn)),
            UIAccessibilityCustomAction(name:AppLanguage.text("Reset zoom"),target:context.coordinator,selector:#selector(Coordinator.resetZoom)),
            UIAccessibilityCustomAction(name:AppLanguage.text("Show or hide controls"),target:context.coordinator,selector:#selector(Coordinator.showControls))]
        return view
    }
    func updateUIView(_ view:ZoomScrollView,context:Context) {
        context.coordinator.onSingleTap = onSingleTap;context.coordinator.onZoomChanged = onZoomChanged;context.coordinator.onSwipeDown = onSwipeDown
        if view.imageView.image?.cgImage !== image {
            view.setZoomScale(1,animated:false);view.imageView.image = UIImage(cgImage:image)
            view.fittedSize = .zero;view.setNeedsLayout()
        }
        if !active && view.zoomScale > 1 { view.setZoomScale(1,animated:false) }
    }
    static func dismantleUIView(_ view:ZoomScrollView,coordinator:Coordinator) {
        view.delegate = nil;view.imageView.image = nil;coordinator.invalidate()
    }
    final class ZoomScrollView:UIScrollView {
        let imageView = UIImageView()
        var fittedSize = CGSize.zero
        override init(frame:CGRect) { super.init(frame:frame);addSubview(imageView) }
        required init?(coder:NSCoder) { fatalError("init(coder:) has not been implemented") }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.width > 0,bounds.height > 0,let image = imageView.image else { return }
            // Refitting at rest avoids image jumps when controls appear/disappear.
            if fittedSize != bounds.size && zoomScale <= 1.01 {
                fittedSize = bounds.size
                let fit = min(bounds.width/image.size.width,bounds.height/image.size.height)
                imageView.frame = CGRect(origin:.zero,size:CGSize(width:image.size.width*fit,height:image.size.height*fit))
                contentSize = imageView.frame.size
            }
            centerImage()
        }
        func centerImage() {
            let x = max(0,(bounds.width-imageView.frame.width)/2),y = max(0,(bounds.height-imageView.frame.height)/2)
            let next = UIEdgeInsets(top:y,left:x,bottom:y,right:x)
            if contentInset != next { contentInset = next }
        }
    }
    final class Coordinator:NSObject,UIScrollViewDelegate,UIGestureRecognizerDelegate {
        weak var view:ZoomScrollView?
        var onSingleTap:(() -> Void)?
        var onZoomChanged:((Bool) -> Void)?
        var onSwipeDown:(() -> Void)?
        weak var dismissGesture:UIPanGestureRecognizer?
        private var zoomed = false
        private var zoomNotification = UUID()
        func invalidate() {
            zoomNotification = UUID();view = nil
            // A cached page must not keep the pager locked after its image
            // scroll view disappears. Cancel any delayed zoom-on callback first.
            if zoomed { zoomed = false;onZoomChanged?(false) }
            onZoomChanged = nil;onSingleTap = nil;onSwipeDown = nil
        }
        func viewForZooming(in scrollView:UIScrollView) -> UIView? { view?.imageView }
        func scrollViewDidZoom(_ scrollView:UIScrollView) {
            guard let view else { return };view.centerImage()
            let next = view.zoomScale > 1.02
            view.panGestureRecognizer.isEnabled = next
            if next != zoomed {
                zoomed = next;zoomNotification = UUID();let token = zoomNotification
                DispatchQueue.main.async { [weak self] in
                    guard let self,self.view != nil,self.zoomNotification == token else { return }
                    self.onZoomChanged?(next)
                }
            }
        }
        func gestureRecognizerShouldBegin(_ gestureRecognizer:UIGestureRecognizer) -> Bool {
            guard gestureRecognizer === dismissGesture,let pan = gestureRecognizer as? UIPanGestureRecognizer,let view else { return true }
            let velocity = pan.velocity(in:view)
            return PhotoPagingGesture.canBeginDismiss(x:Double(velocity.x),y:Double(velocity.y),zoom:Double(view.zoomScale))
        }
        func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer) -> Bool {
            guard gestureRecognizer === dismissGesture || other === dismissGesture,let view else { return false }
            // Even a swipe that starts diagonally must remain available to the
            // page controller; final travel decides whether dismissal occurs.
            return view.zoomScale <= 1.02 && gestureRecognizer is UIPanGestureRecognizer && other is UIPanGestureRecognizer
        }
        @objc func dismissPan(_ gesture:UIPanGestureRecognizer) {
            guard gesture.state == .ended,let view else { return }
            let offset = gesture.translation(in:view),velocity = gesture.velocity(in:view)
            if PhotoPagingGesture.shouldDismiss(x:Double(offset.x),y:Double(offset.y),velocityY:Double(velocity.y),zoom:Double(view.zoomScale)) { onSwipeDown?() }
        }
        @objc func singleTap() { onSingleTap?() }
        @objc func doubleTap(_ gesture:UITapGestureRecognizer) {
            guard let view else { return }
            if view.zoomScale > 1.02 { view.setZoomScale(1,animated:true) }
            else {
                let point = gesture.location(in:view.imageView),scale:CGFloat = 2.5
                let size = CGSize(width:view.bounds.width/scale,height:view.bounds.height/scale)
                view.zoom(to:CGRect(x:point.x-size.width/2,y:point.y-size.height/2,width:size.width,height:size.height),animated:true)
            }
        }
        @objc func zoomIn() -> Bool { view?.setZoomScale(2.5,animated:true);return true }
        @objc func resetZoom() -> Bool { view?.setZoomScale(1,animated:true);return true }
        @objc func showControls() -> Bool { onSingleTap?();return true }
    }
}
#endif
