import Foundation

/// Horizontal and diagonal pans belong to the photo pager, never dismissal.
enum PhotoPagingGesture {
    static func canBeginDismiss(x:Double,y:Double,zoom:Double) -> Bool {
        [x,y,zoom].allSatisfy(\.isFinite) && zoom >= 1 && zoom <= 1.02 && y > 0 && y > abs(x)*1.5
    }
    static func shouldDismiss(x:Double,y:Double,velocityY:Double,zoom:Double) -> Bool {
        canBeginDismiss(x:x,y:y,zoom:zoom) && velocityY.isFinite && (y > 110 || (y > 40 && velocityY > 800))
    }
}
