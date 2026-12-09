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
            let solved = try EnvelopeRegistration.solve(matches)
            guard maximumResidual.isFinite,abs(solved.maximumResidual-maximumResidual) < 1e-8 else { throw Failure.inconsistentEvidence }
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
    static func solve(_ matches:[Match],tolerance:Double = 0.05) throws -> Result {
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
