import XCTest
@testable import RoomScanner

final class TapMeasurementDraftTests:XCTestCase {
    private func hit(_ x:Double,time:Double = 10) -> ElementMeasurement.Hit {
        .init(position:.init(x:x,y:0,z:0),normal:nil,method:.plane,frameID:UUID(),frameTime:time,ageSeconds:0.1,trackingStable:true)
    }
    func testInterruptedPairCannotCrossSessionsAndCompletedEvidenceIsRetained() throws {
        var draft = TapMeasurementDraft()
        try draft.add(hit(0));try draft.add(hit(2));try draft.add(hit(3))
        draft.invalidate()
        XCTAssertNil(draft.first);XCTAssertThrowsError(try draft.add(hit(4)))
        let observation = try draft.observation(quantity:.wallLength)
        XCTAssertEqual(observation.metres,2);XCTAssertNil(observation.roomID);XCTAssertNil(observation.snapshotID)
        var document = ElementMeasurement.Document(projectID:UUID())
        document.sessions = [draft.session];document.observations = [observation]
        try document.validate()
        XCTAssertNotEqual(draft.session.id,TapMeasurementDraft().session.id)
    }
    func testInvalidHitsAndReversedTimeCannotProduceARepeat() throws {
        var draft = TapMeasurementDraft(),stale = hit(0);stale.ageSeconds = 0.6
        XCTAssertThrowsError(try draft.add(stale));XCTAssertNil(draft.first)
        try draft.add(hit(0));XCTAssertThrowsError(try draft.add(hit(2,time:9)))
        XCTAssertTrue(draft.repeats.isEmpty)
        XCTAssertThrowsError(try draft.add(hit(0)))
        try draft.add(hit(2,time:11));XCTAssertEqual(draft.repeats.count,1)
    }
    func testRepeatLimitMedianAndRawEvidence() throws {
        var draft = TapMeasurementDraft()
        for i in 1...20 { try draft.add(hit(0));try draft.add(hit(Double(i))) }
        XCTAssertThrowsError(try draft.add(hit(0)))
        let value = try draft.observation(quantity:.openingWidth)
        XCTAssertEqual(value.metres,10.5);XCTAssertEqual(value.repeats.count,20)
        XCTAssertEqual(value.repeats[19].hits[1].position.x,20);XCTAssertNil(value.accuracyMm)
    }
}
