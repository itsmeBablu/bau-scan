import Foundation

/// Moves only a drawing annotation, never the dimension endpoints or its value.
enum DrawingTextPlacement {
    static func position(origin:Point2D,bounds:Rect2D,normal:Point2D,region:Rect2D,obstacles:[Rect2D],step:Double) -> Point2D? {
        guard [origin.x,origin.y,bounds.minX,bounds.minY,bounds.maxX,bounds.maxY,normal.x,normal.y,region.minX,region.minY,region.maxX,region.maxY,step].allSatisfy(\.isFinite),
              bounds.width > 0,bounds.height > 0,region.width > 0,region.height > 0,step > 0,step <= 100,
              obstacles.count <= 20000,abs(normal.x*normal.x+normal.y*normal.y-1) < 1e-6 else { return nil }
        for lane in 0...12 {
            for sign in lane == 0 ? [1.0] : [1.0,-1.0] {
                let delta = normal*(Double(lane)*sign*step)
                let box = Rect2D(minX:bounds.minX+delta.x,minY:bounds.minY+delta.y,maxX:bounds.maxX+delta.x,maxY:bounds.maxY+delta.y)
                guard box.minX >= region.minX,box.maxX <= region.maxX,box.minY >= region.minY,box.maxY <= region.maxY,
                      !obstacles.contains(where:{ box.minX < $0.maxX+2 && box.maxX+2 > $0.minX && box.minY < $0.maxY+2 && box.maxY+2 > $0.minY }) else { continue }
                return origin+delta
            }
        }
        return nil
    }
}
