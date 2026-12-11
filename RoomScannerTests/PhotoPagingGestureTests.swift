import XCTest
@testable import RoomScanner
final class PhotoPagingGestureTests:XCTestCase {
    func testHorizontalPagingNeverStartsOrTriggersDismissal() {
        for x in [-500.0,-100,100,500] {
            XCTAssertFalse(PhotoPagingGesture.canBeginDismiss(x:x,y:20,zoom:1))
            XCTAssertFalse(PhotoPagingGesture.shouldDismiss(x:x,y:20,velocityY:1000,zoom:1))
        }
        XCTAssertFalse(PhotoPagingGesture.canBeginDismiss(x:100,y:100,zoom:1))
        XCTAssertFalse(PhotoPagingGesture.canBeginDismiss(x:0,y:-200,zoom:1))
    }
    func testDownwardDismissalRequiresFitScaleAndDeliberateTravelOrVelocity() {
        XCTAssertTrue(PhotoPagingGesture.canBeginDismiss(x:5,y:80,zoom:1))
        XCTAssertTrue(PhotoPagingGesture.shouldDismiss(x:5,y:120,velocityY:100,zoom:1))
        XCTAssertFalse(PhotoPagingGesture.shouldDismiss(x:0,y:20,velocityY:1000,zoom:1))
        XCTAssertFalse(PhotoPagingGesture.shouldDismiss(x:0,y:120,velocityY:1000,zoom:2.5))
        XCTAssertFalse(PhotoPagingGesture.canBeginDismiss(x:.nan,y:100,zoom:1))
    }
}
