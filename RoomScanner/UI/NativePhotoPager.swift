#if os(iOS)
import SwiftUI
import UIKit

/// One native paging owner; image panning owns a zoomed photo instead.
struct NativePhotoPager:UIViewControllerRepresentable {
    let photos:[SurveyPhotoImage]
    @Binding var selected:UUID?
    var reduceMotion = false
    var onSingleTap:() -> Void
    var onSwipeDown:() -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context:Context) -> UIPageViewController {
        let pager = UIPageViewController(transitionStyle:.scroll,navigationOrientation:.horizontal)
        pager.view.backgroundColor = .black
        context.coordinator.pager = pager;pager.delegate = context.coordinator
        pager.dataSource = context.coordinator
        context.coordinator.update(self)
        return pager
    }
    func updateUIViewController(_ pager:UIPageViewController,context:Context) { context.coordinator.update(self) }
    static func dismantleUIViewController(_ pager:UIPageViewController,coordinator:Coordinator) {
        coordinator.active = false;pager.delegate = nil;pager.dataSource = nil;coordinator.pages.removeAll();coordinator.pager = nil
    }
    final class Page:UIHostingController<SurveyPhotoCanvas> {
        let photoID:UUID
        init(id:UUID,rootView:SurveyPhotoCanvas) { photoID = id;super.init(rootView:rootView);view.backgroundColor = .black;overrideUserInterfaceStyle = .dark }
        @MainActor required dynamic init?(coder:NSCoder) { fatalError("init(coder:) has not been implemented") }
    }
    final class Coordinator:NSObject,UIPageViewControllerDataSource,UIPageViewControllerDelegate {
        var active = true
        var parent:NativePhotoPager
        weak var pager:UIPageViewController?
        var pages:[UUID:Page] = [:]
        private(set) var visible:UUID?
        private var transitioning = false
        private var pending:UUID?
        private var zoomedPages:Set<UUID> = []
        init(_ parent:NativePhotoPager) { self.parent = parent }
        func update(_ next:NativePhotoPager) {
            guard active else { return }
            parent = next
            guard let target = next.selected.flatMap({id in next.photos.contains(where:{$0.id == id}) ? id : nil}) ?? next.photos.first?.id else { return }
            guard target != visible else { return }
            if transitioning { pending = target;return }
            show(target,animated:visible != nil && !next.reduceMotion)
        }
        func page(_ id:UUID) -> Page? {
            if let cached = pages[id] { return cached }
            guard let photo = parent.photos.first(where:{$0.id == id}) else { return nil }
            let canvas = SurveyPhotoCanvas(data:photo.jpegData,cameraPose:photo.photo.pose,active:true,
                onZoomChanged:{ [weak self] value in self?.zoomChanged(value,id:id) },
                onSwipeDown:{ [weak self] in self?.swipeDown() },
                onSingleTap:{ [weak self] in self?.singleTap() })
            let result = Page(id:id,rootView:canvas);pages[id] = result;return result
        }
        private func singleTap() { guard active else { return };parent.onSingleTap() }
        private func swipeDown() { guard active else { return };parent.onSwipeDown() }
        func zoomChanged(_ zoomed:Bool,id:UUID) {
            guard active else { return }
            if zoomed { zoomedPages.insert(id) } else { zoomedPages.remove(id) }
            guard id == visible else { return }
            // Public page-controller API disables interactive page changes while
            // the current image owns panning. No private subview recognizer access.
            pager?.dataSource = zoomed ? nil : self
        }
        private func show(_ id:UUID,animated:Bool) {
            guard active,let pager,let target = page(id) else { return }
            let old = parent.photos.firstIndex(where:{$0.id == visible}) ?? 0
            let next = parent.photos.firstIndex(where:{$0.id == id}) ?? 0
            transitioning = true
            if !animated {
                pager.setViewControllers([target],direction:next >= old ? .forward : .reverse,animated:false)
                settle(id);return
            }
            pager.setViewControllers([target],direction:next >= old ? .forward : .reverse,animated:animated) { [weak self] _ in
                self?.settle(id)
            }
        }
        private func settle(_ id:UUID) {
            guard active else { return }
            visible = id;transitioning = false;pager?.dataSource = zoomedPages.contains(id) ? nil : self
            if let index = parent.photos.firstIndex(where:{$0.id == id}) {
                let keep = Set(parent.photos.enumerated().filter { abs($0.offset-index) <= 1 }.map { $0.element.id })
                // Release old zoom/decoded page state only after the transition.
                pages = pages.filter { keep.contains($0.key) };zoomedPages.formIntersection(keep)
            }
            if let next = pending { pending = nil;if next != id { show(next,animated:!parent.reduceMotion);return } }
            if parent.selected != id { parent.selected = id }
        }
        func pageViewController(_ pageViewController:UIPageViewController,viewControllerBefore viewController:UIViewController) -> UIViewController? {
            adjacent(viewController,delta:-1)
        }
        func pageViewController(_ pageViewController:UIPageViewController,viewControllerAfter viewController:UIViewController) -> UIViewController? {
            adjacent(viewController,delta:1)
        }
        private func adjacent(_ controller:UIViewController,delta:Int) -> UIViewController? {
            guard let current = controller as? Page,let index = parent.photos.firstIndex(where:{$0.id == current.photoID}),parent.photos.indices.contains(index+delta) else { return nil }
            return page(parent.photos[index+delta].id)
        }
        func pageViewController(_ pageViewController:UIPageViewController,willTransitionTo pendingViewControllers:[UIViewController]) { transitioning = true }
        func pageViewController(_ pageViewController:UIPageViewController,didFinishAnimating finished:Bool,previousViewControllers:[UIViewController],transitionCompleted completed:Bool) {
            guard let current = pageViewController.viewControllers?.first as? Page else { transitioning = false;return }
            settle(current.photoID)
        }
    }
}
#endif
