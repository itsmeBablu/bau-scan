#if canImport(RoomPlan)
import RoomPlan

/// Observes snapshots and routes raw final data for custom presentation.
final class RoomCheckpointObserver: RoomCaptureSessionDelegate {
    weak var forward: (any RoomCaptureSessionDelegate)?
    var onUpdate: ((CapturedRoom)->Void)?
    var onEnd: ((CapturedRoomData,(any Error)?)->Void)?
    var onInstruction: ((RoomCaptureSession.Instruction)->Void)?
    func captureSession(_ session:RoomCaptureSession,didUpdate room:CapturedRoom) { forward?.captureSession(session,didUpdate:room); onUpdate?(room) }
    func captureSession(_ session:RoomCaptureSession,didAdd room:CapturedRoom) { forward?.captureSession(session,didAdd:room); onUpdate?(room) }
    func captureSession(_ session:RoomCaptureSession,didChange room:CapturedRoom) { forward?.captureSession(session,didChange:room); onUpdate?(room) }
    func captureSession(_ session:RoomCaptureSession,didRemove room:CapturedRoom) { forward?.captureSession(session,didRemove:room); onUpdate?(room) }
    func captureSession(_ session:RoomCaptureSession,didProvide instruction:RoomCaptureSession.Instruction) { forward?.captureSession(session,didProvide:instruction);onInstruction?(instruction) }
    func captureSession(_ session:RoomCaptureSession,didStartWith configuration:RoomCaptureSession.Configuration) { forward?.captureSession(session,didStartWith:configuration) }
    func captureSession(_ session:RoomCaptureSession,didEndWith data:CapturedRoomData,error:(any Error)?) { forward?.captureSession(session,didEndWith:data,error:error);onEnd?(data,error) }
}
#endif
