#if os(iOS)
import XCTest
import UIKit
@testable import RoomScanner

final class PhotoZoomScrollViewTests:XCTestCase {
    @MainActor private func image(_ size:CGSize) -> UIImage {
        UIGraphicsImageRenderer(size:size).image { context in UIColor.red.setFill();context.fill(CGRect(origin:.zero,size:size)) }
    }
    @MainActor func testPortraitAndLandscapeStayFittedWithoutScreenRotation() {
        let view = PhotoZoomScrollView.ZoomScrollView(frame:CGRect(x:0,y:0,width:390,height:844))
        view.imageView.image = image(CGSize(width:200,height:400));view.layoutSubviews()
        XCTAssertEqual(view.imageView.frame.width,390,accuracy:0.01)
        XCTAssertEqual(view.imageView.frame.height,780,accuracy:0.01)
        XCTAssertEqual(view.contentInset.top,32,accuracy:0.01)
        view.imageView.image = image(CGSize(width:400,height:200));view.fittedSize = .zero;view.layoutSubviews()
        XCTAssertEqual(view.imageView.frame.height,195,accuracy:0.01)
        XCTAssertEqual(view.contentInset.top,324.5,accuracy:0.01)
    }
    @MainActor func testDismissRecognizerDoesNotBlockParentPagePan() {
        let view = PhotoZoomScrollView.ZoomScrollView(frame:CGRect(x:0,y:0,width:390,height:844))
        let delegate = PhotoZoomScrollView.Coordinator();delegate.view = view;view.delegate = delegate
        view.minimumZoomScale = 1;view.maximumZoomScale = 6
        view.imageView.image = image(CGSize(width:200,height:400));view.layoutSubviews()
        let dismiss = UIPanGestureRecognizer(),pager = UIPanGestureRecognizer()
        delegate.dismissGesture = dismiss
        XCTAssertTrue(delegate.gestureRecognizer(dismiss,shouldRecognizeSimultaneouslyWith:pager))
        view.setZoomScale(2.5,animated:false)
        XCTAssertFalse(delegate.gestureRecognizer(dismiss,shouldRecognizeSimultaneouslyWith:pager))
    }
    @MainActor func testOnlyZoomedImageOwnsPanningAndReturnsToFittedLayout() {
        let view = PhotoZoomScrollView.ZoomScrollView(frame:CGRect(x:0,y:0,width:390,height:844))
        let delegate = PhotoZoomScrollView.Coordinator();delegate.view = view;view.delegate = delegate
        view.minimumZoomScale = 1;view.maximumZoomScale = 6
        view.imageView.image = image(CGSize(width:200,height:400));view.layoutSubviews()
        view.setZoomScale(2.5,animated:false);delegate.scrollViewDidZoom(view)
        XCTAssertTrue(view.panGestureRecognizer.isEnabled)
        view.setZoomScale(1,animated:false);delegate.scrollViewDidZoom(view)
        XCTAssertFalse(view.panGestureRecognizer.isEnabled)
        view.frame.size = CGSize(width:844,height:390);view.layoutSubviews()
        XCTAssertEqual(view.imageView.frame.height,390,accuracy:0.01)
        XCTAssertEqual(view.imageView.frame.width,195,accuracy:0.01)
    }
}
#endif

#if os(iOS)
final class NativePhotoPagerTests:XCTestCase {
    @MainActor private func photos() -> [SurveyPhotoImage] {
        let data = UIGraphicsImageRenderer(size:CGSize(width:8,height:12)).jpegData(withCompressionQuality:0.8) { context in
            UIColor.blue.setFill();context.fill(CGRect(x:0,y:0,width:8,height:12))
        }
        return (1...4).map { SurveyPhotoImage(photo:.init(id:UUID(),number:$0,pose:[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1],timestamp:0),jpegData:data) }
    }
    @MainActor func testNativePagingHasStablePagesAndOnlyCurrentZoomDisablesSwiping() async throws {
        let photos = photos();var selected:UUID? = photos[0].id
        let parent = NativePhotoPager(photos:photos,selected:.init(get:{selected},set:{selected = $0}),reduceMotion:true,onSingleTap:{},onSwipeDown:{})
        let coordinator = NativePhotoPager.Coordinator(parent)
        let pager = UIPageViewController(transitionStyle:.scroll,navigationOrientation:.horizontal)
        coordinator.pager = pager;pager.delegate = coordinator;pager.dataSource = coordinator
        coordinator.update(parent)
        try await Task.sleep(for:.milliseconds(100))
        let first = try XCTUnwrap(coordinator.page(photos[0].id))
        XCTAssertTrue(first === coordinator.page(photos[0].id))
        coordinator.zoomChanged(true,id:photos[0].id);XCTAssertNil(pager.dataSource)
        coordinator.zoomChanged(false,id:photos[0].id);XCTAssertNotNil(pager.dataSource)
        selected = photos[2].id;coordinator.update(parent)
        try await Task.sleep(for:.milliseconds(100))
        XCTAssertEqual(coordinator.visible,photos[2].id)
        XCTAssertLessThanOrEqual(coordinator.pages.count,3)
        coordinator.zoomChanged(true,id:photos[2].id)
        coordinator.zoomChanged(false,id:photos[0].id)
        XCTAssertNil(pager.dataSource,"Offscreen decode/zoom events cannot take paging ownership")
        coordinator.zoomChanged(false,id:photos[2].id);XCTAssertNotNil(pager.dataSource)
        XCTAssertEqual(selected,photos[2].id)
    }
}
#endif

#if os(iOS)
extension PhotoZoomScrollViewTests {
    @MainActor func testDismantledZoomReleasesPagingOwnershipAndCancelsQueuedEvents() async {
        let view = PhotoZoomScrollView.ZoomScrollView(frame:CGRect(x:0,y:0,width:390,height:844))
        let coordinator = PhotoZoomScrollView.Coordinator();coordinator.view = view;view.delegate = coordinator
        view.minimumZoomScale = 1;view.maximumZoomScale = 6
        view.imageView.image = image(CGSize(width:200,height:400));view.layoutSubviews()
        var events:[Bool] = [];coordinator.onZoomChanged = { events.append($0) }
        view.setZoomScale(2.5,animated:false);coordinator.scrollViewDidZoom(view)
        PhotoZoomScrollView.dismantleUIView(view,coordinator:coordinator)
        await Task.yield()
        XCTAssertEqual(events,[false],"Disposed zoom must release paging and cannot publish a queued zoom-on event")
        XCTAssertNil(coordinator.view)
    }
}

extension NativePhotoPagerTests {
    @MainActor func testDisposedPageCannotToggleControlsOrDismissANewerGallery() throws {
        let photos = photos();var selected:UUID? = photos[0].id
        var taps = 0,dismisses = 0
        let parent = NativePhotoPager(photos:photos,selected:.init(get:{selected},set:{selected = $0}),reduceMotion:true,
            onSingleTap:{taps += 1},onSwipeDown:{dismisses += 1})
        let coordinator = NativePhotoPager.Coordinator(parent)
        let pager = UIPageViewController(transitionStyle:.scroll,navigationOrientation:.horizontal)
        coordinator.pager = pager;coordinator.update(parent)
        let page = try XCTUnwrap(coordinator.page(photos[0].id))
        XCTAssertEqual(page.overrideUserInterfaceStyle,.dark,"Hosted loading/error text must retain the black gallery's dark theme")
        let canvas = page.rootView
        NativePhotoPager.dismantleUIViewController(pager,coordinator:coordinator)
        canvas.onSingleTap?();canvas.onSwipeDown?()
        XCTAssertEqual(taps,0);XCTAssertEqual(dismisses,0)
        XCTAssertTrue(coordinator.pages.isEmpty)
    }
}
#endif
