import Foundation

enum RegisteredEnvelopeApplication {
    static func apply(_ envelope:ArchitecturalEnvelope,source:ProjectReference,matches:[EnvelopeRegistration.Match],to floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        guard source.kind == .technicalRoom else { throw EnvelopeRegistration.Failure.insufficientEvidence }
        let registration = try EnvelopeRegistration.solve(matches)
        var result = floor
        let registered = registration.apply(envelope)
        result.observedRoofWindows = registered.faces.filter { [.window,.door].contains($0.kind) }
        result.envelope = .init(faces:registered.faces.filter { $0.kind != .window && $0.kind != .door })
        result.envelopeRegistration = .init(source:source,matches:matches,maximumResidual:registration.maximumResidual)
        if !result.sources.contains(source) { result.sources.append(source) }
        // Existing openings belonged to the previous envelope and must be
        // confirmed against new host faces rather than carried across blindly.
        result.inclinedOpenings = nil
        return result
    }
}
