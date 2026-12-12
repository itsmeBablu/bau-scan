import Foundation

/// Deterministic robust plane fit over observed points. Residuals describe the
/// fit only, never device accuracy. No furniture inference or missing faces.
enum ObservedPlaneFit {
    struct Plane {
        var origin:TechnicalPoint3
        var normal:TechnicalPoint3
        var maximumResidual:Double
        var inlierCount:Int
        func signedDistance(_ p:TechnicalPoint3) -> Double { ObservedPlaneFit.dot(ObservedPlaneFit.subtract(p,origin),normal) }
        func project(_ p:TechnicalPoint3) -> TechnicalPoint3 { ObservedPlaneFit.subtract(p,ObservedPlaneFit.scale(normal,signedDistance(p))) }
    }
    static func subtract(_ a:TechnicalPoint3,_ b:TechnicalPoint3) -> TechnicalPoint3 { .init(x:a.x-b.x,y:a.y-b.y,z:a.z-b.z) }
    static func scale(_ a:TechnicalPoint3,_ s:Double) -> TechnicalPoint3 { .init(x:a.x*s,y:a.y*s,z:a.z*s) }
    static func dot(_ a:TechnicalPoint3,_ b:TechnicalPoint3) -> Double { a.x*b.x+a.y*b.y+a.z*b.z }
    private static func cross(_ a:TechnicalPoint3,_ b:TechnicalPoint3) -> TechnicalPoint3 { .init(x:a.y*b.z-a.z*b.y,y:a.z*b.x-a.x*b.z,z:a.x*b.y-a.y*b.x) }
    private static func length(_ p:TechnicalPoint3) -> Double { sqrt(dot(p,p)) }
    static func fit(_ points:[TechnicalPoint3],tolerance:Double = 0.03) -> Plane? {
        guard (3...4000).contains(points.count) else { return nil }
        return fit(points,weights:Array(repeating:1,count:points.count),tolerance:tolerance)
    }
    /// Weighted orthogonal least squares over robustly supported inliers. Weights
    /// are caller-supplied relative reliability, not accuracy probabilities. This
    /// does not relax the existing spatial-support/outlier/degeneracy gates.
    static func fit(_ points:[TechnicalPoint3],weights:[Double],tolerance:Double = 0.03) -> Plane? {
        guard points.count >= 3,points.count <= 4000,tolerance.isFinite,(0.001...0.05).contains(tolerance),
              weights.count == points.count,weights.allSatisfy({$0.isFinite && (0.0001...1).contains($0)}),
              points.allSatisfy({ [$0.x,$0.y,$0.z].allSatisfy({$0.isFinite && abs($0) < 100_000}) }) else { return nil }
        var best:[Int] = [],bestError = Double.infinity
        // Fixed hypotheses make identical evidence reproduce identical geometry.
        let attempts = min(128,points.count*4)
        for i in 0..<attempts {
            let a = points[(i*17)%points.count],b = points[(i*31+1)%points.count],c = points[(i*47+2)%points.count]
            let n = cross(subtract(b,a),subtract(c,a)),size = length(n)
            guard size > 1e-6 else { continue }
            let normal = scale(n,1/size)
            let distances = points.map { abs(dot(subtract($0,a),normal)) }
            let inliers = points.indices.filter { distances[$0] <= tolerance }
            let error = inliers.reduce(0) { $0+weights[$1]*distances[$1]*distances[$1] }
            if inliers.count > best.count || (inliers.count == best.count && error < bestError) { best = inliers;bestError = error }
        }
        guard best.count >= 3,Double(best.count)/Double(points.count) >= 0.8 else { return nil }
        let weight = best.reduce(0) {$0+weights[$1]}
        let center = TechnicalPoint3(x:best.reduce(0){$0+weights[$1]*points[$1].x}/weight,
            y:best.reduce(0){$0+weights[$1]*points[$1].y}/weight,z:best.reduce(0){$0+weights[$1]*points[$1].z}/weight)
        var matrix = Array(repeating:0.0,count:9),vectors = [1.0,0,0,0,1,0,0,0,1]
        for index in best {
            let p = subtract(points[index],center),v = [p.x,p.y,p.z]
            for row in 0..<3 { for column in 0..<3 { matrix[row*3+column] += weights[index]*v[row]*v[column]/weight } }
        }
        // Jacobi diagonalisation of the symmetric 3x3 covariance matrix.
        for _ in 0..<40 {
            var p = 0,q = 1
            for pair in [(0,2),(1,2)] where abs(matrix[pair.0*3+pair.1]) > abs(matrix[p*3+q]) { p = pair.0;q = pair.1 }
            if abs(matrix[p*3+q]) < 1e-14 { break }
            let angle = 0.5*atan2(2*matrix[p*3+q],matrix[q*3+q]-matrix[p*3+p]),c = cos(angle),s = sin(angle)
            let app = matrix[p*3+p],aqq = matrix[q*3+q],apq = matrix[p*3+q]
            for k in 0..<3 where k != p && k != q {
                let x = matrix[k*3+p],y = matrix[k*3+q]
                matrix[k*3+p] = c*x-s*y;matrix[p*3+k] = matrix[k*3+p]
                matrix[k*3+q] = s*x+c*y;matrix[q*3+k] = matrix[k*3+q]
            }
            matrix[p*3+p] = c*c*app-2*s*c*apq+s*s*aqq
            matrix[q*3+q] = s*s*app+2*s*c*apq+c*c*aqq
            matrix[p*3+q] = 0;matrix[q*3+p] = 0
            for k in 0..<3 {
                let x = vectors[k*3+p],y = vectors[k*3+q]
                vectors[k*3+p] = c*x-s*y;vectors[k*3+q] = s*x+c*y
            }
        }
        let eigen = (0..<3).sorted { matrix[$0*3+$0] < matrix[$1*3+$1] }
        guard matrix[eigen[1]*3+eigen[1]] > 1e-6 else { return nil }
        let index = eigen[0],n = TechnicalPoint3(x:vectors[index],y:vectors[3+index],z:vectors[6+index])
        let residual = best.map { abs(dot(subtract(points[$0],center),n)) }.max() ?? .infinity
        guard residual <= tolerance else { return nil }
        return .init(origin:center,normal:n,maximumResidual:residual,inlierCount:best.count)
    }
}
