import Foundation
import simd

enum EnvelopeRegistration {
    enum Failure:Error { case insufficientEvidence, inconsistentEvidence }
    struct Match:Codable,Equatable { var survey:TechnicalPoint3;var architecture:TechnicalPoint3 }
    struct Record:Codable,Equatable {
        var source:ProjectReference
        var matches:[Match]
        var maximumResidual:Double
        func validate() throws {
            guard maximumResidual.isFinite,maximumResidual >= 0 else { throw Failure.inconsistentEvidence }
            // Legacy journals stored the first-three-point solver's residual.
            // Validate that exact historical calculation without moving already
            // accepted faces or rewriting provenance during a read.
            if let solved = try? EnvelopeRegistration.solve(matches),abs(solved.maximumResidual-maximumResidual) < 1e-8 { return }
            let legacy = try EnvelopeRegistration.legacySolve(matches)
            guard abs(legacy.maximumResidual-maximumResidual) < 1e-8 else { throw Failure.inconsistentEvidence }
        }
    }
    struct Result {
        var rotation:simd_double3x3
        var translation:SIMD3<Double>
        var maximumResidual:Double
        func apply(_ p:TechnicalPoint3) -> TechnicalPoint3 {
            let value = rotation*SIMD3(p.x,p.y,p.z)+translation
            return .init(x:value.x,y:value.y,z:value.z)
        }
        func apply(_ envelope:ArchitecturalEnvelope) -> ArchitecturalEnvelope {
            var result = envelope
            for i in result.faces.indices {
                result.faces[i].vertices = result.faces[i].vertices.map(apply)
                result.faces[i].originalVertices = result.faces[i].originalVertices?.map(apply)
            }
            return result
        }
    }
    /// Least-squares rigid fit of every correspondence (Horn quaternion method).
    /// Translation/rotation only: no scale, reflection, outlier removal or edit
    /// is applied automatically. The maximum residual still gates the preview.
    static func solve(_ matches:[Match],tolerance:Double = 0.05) throws -> Result {
        guard (3...1000).contains(matches.count),tolerance.isFinite,tolerance > 0 else { throw Failure.insufficientEvidence }
        func vector(_ p:TechnicalPoint3) -> SIMD3<Double> { .init(p.x,p.y,p.z) }
        guard matches.allSatisfy({ [$0.survey.x,$0.survey.y,$0.survey.z,$0.architecture.x,$0.architecture.y,$0.architecture.z].allSatisfy(\.isFinite) }) else { throw Failure.insufficientEvidence }
        // Stable summation order makes equivalent point sets independent of tap order.
        let ordered = matches.sorted { a,b in
            let x = [a.survey.x,a.survey.y,a.survey.z,a.architecture.x,a.architecture.y,a.architecture.z]
            let y = [b.survey.x,b.survey.y,b.survey.z,b.architecture.x,b.architecture.y,b.architecture.z]
            return x.lexicographicallyPrecedes(y)
        }
        let source = ordered.map { vector($0.survey) },target = ordered.map { vector($0.architecture) }
        func spread(_ points:[SIMD3<Double>]) -> Bool {
            var pair = (0,1),longest = 0.0
            for i in points.indices { for j in points.indices where j > i {
                let length = simd_distance(points[i],points[j])
                if length > longest { longest = length;pair = (i,j) }
            } }
            guard longest > 0.2 else { return false }
            let direction = (points[pair.1]-points[pair.0])/longest
            return points.contains { simd_length(simd_cross(direction,$0-points[pair.0])) > 0.2 }
        }
        guard spread(source),spread(target) else { throw Failure.insufficientEvidence }
        let count = Double(source.count)
        let a = source.reduce(SIMD3<Double>.zero,+)/count,b = target.reduce(SIMD3<Double>.zero,+)/count
        var covariance = Array(repeating:Array(repeating:0.0,count:3),count:3)
        for (p,q) in zip(source,target) {
            let x = p-a,y = q-b
            for i in 0..<3 { for j in 0..<3 { covariance[i][j] += x[i]*y[j] } }
        }
        let s = covariance,trace = s[0][0]+s[1][1]+s[2][2]
        var matrix = [
            [trace,s[1][2]-s[2][1],s[2][0]-s[0][2],s[0][1]-s[1][0]],
            [s[1][2]-s[2][1],s[0][0]-s[1][1]-s[2][2],s[0][1]+s[1][0],s[0][2]+s[2][0]],
            [s[2][0]-s[0][2],s[0][1]+s[1][0],-s[0][0]+s[1][1]-s[2][2],s[1][2]+s[2][1]],
            [s[0][1]-s[1][0],s[0][2]+s[2][0],s[1][2]+s[2][1],-s[0][0]-s[1][1]+s[2][2]]
        ]
        var vectors = (0..<4).map { i in (0..<4).map { i == $0 ? 1.0 : 0.0 } }
        // Symmetric Jacobi eigensolver chooses the largest algebraic eigenvalue;
        // power iteration alone can select the wrong rotation for planar sets.
        for _ in 0..<80 {
            var p = 0,q = 1
            for i in 0..<4 { for j in (i+1)..<4 where abs(matrix[i][j]) > abs(matrix[p][q]) { p = i;q = j } }
            if abs(matrix[p][q]) <= max(1,abs(trace))*1e-13 { break }
            let angle = 0.5*atan2(2*matrix[p][q],matrix[q][q]-matrix[p][p])
            let c = cos(angle),sine = sin(angle),pp = matrix[p][p],qq = matrix[q][q],pq = matrix[p][q]
            for k in 0..<4 where k != p && k != q {
                let x = matrix[k][p],y = matrix[k][q]
                matrix[k][p] = c*x-sine*y;matrix[p][k] = matrix[k][p]
                matrix[k][q] = sine*x+c*y;matrix[q][k] = matrix[k][q]
            }
            matrix[p][p] = c*c*pp-2*c*sine*pq+sine*sine*qq
            matrix[q][q] = sine*sine*pp+2*c*sine*pq+c*c*qq
            matrix[p][q] = 0;matrix[q][p] = 0
            for k in 0..<4 {
                let x = vectors[k][p],y = vectors[k][q]
                vectors[k][p] = c*x-sine*y;vectors[k][q] = sine*x+c*y
            }
        }
        let eigen = (0..<4).max(by:{matrix[$0][$0] < matrix[$1][$1]})!
        let quaternion = simd_quatd(ix:vectors[1][eigen],iy:vectors[2][eigen],iz:vectors[3][eigen],r:vectors[0][eigen])
        let rotation = simd_double3x3(simd_normalize(quaternion)),translation = b-rotation*a
        let residual = zip(source,target).map { simd_distance(rotation*$0.0+translation,$0.1) }.max() ?? .infinity
        guard residual.isFinite,residual <= tolerance,simd_determinant(rotation) > 0.999999 else { throw Failure.inconsistentEvidence }
        return .init(rotation:rotation,translation:translation,maximumResidual:residual)
    }

    private static func legacySolve(_ matches:[Match],tolerance:Double = 0.05) throws -> Result {
        guard matches.count >= 3,matches.count <= 1000,tolerance.isFinite,tolerance > 0 else { throw Failure.insufficientEvidence }
        func vector(_ p:TechnicalPoint3) -> SIMD3<Double> { SIMD3(p.x,p.y,p.z) }
        let source = matches.map { vector($0.survey) },target = matches.map { vector($0.architecture) }
        guard (source+target).allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else { throw Failure.insufficientEvidence }
        func basis(_ points:[SIMD3<Double>]) throws -> simd_double3x3 {
            let a = points[1]-points[0],b = points[2]-points[0]
            guard simd_length(a) > 0.2,simd_length(simd_cross(a,b)) > 0.04 else { throw Failure.insufficientEvidence }
            let x = simd_normalize(a),z = simd_normalize(simd_cross(a,b)),y = simd_cross(z,x)
            return simd_double3x3(columns:(x,y,z))
        }
        let rotation = try basis(target)*basis(source).transpose
        let translation = target[0]-rotation*source[0]
        let residual = zip(source,target).map { simd_distance(rotation*$0.0+translation,$0.1) }.max() ?? .infinity
        guard residual <= tolerance else { throw Failure.inconsistentEvidence }
        return Result(rotation:rotation,translation:translation,maximumResidual:residual)
    }
}
