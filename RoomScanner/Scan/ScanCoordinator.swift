#if canImport(RoomPlan)
import Foundation
import Observation
import ARKit
import RoomPlan
import AVFoundation

/// Continuous House capture uses the November 23 RoomPlan session path.
/// Checkpoints, notes and recovery observe that world; they never replace the
/// final RoomBuilder result with a live snapshot. Native RoomCaptureView keeps
/// its original coaching, furniture graphics and one-Finish final processing.
@Observable
@MainActor
final class ScanCoordinator {
    enum State: Equatable {
        case idle, scanning, processing, roomSaved
        case finished(ScanResult)
        /// House mode: alignment in progress.
        case merging
        case finishedHouse(HouseScanResult)
        case failed(AppError)
    }

    /// House result ready to be saved.
    struct HouseScanResult: Equatable {
        let structure: StructureInput
        let capturedStructureData: Data
        let usdzData: Data?
        /// Captures per room (key: room ID) — `room.json`, parametric USDZ, and mesh.
        let rooms: [UUID: RoomCapture]
        var observationRecovery:CaptureObservationRecovery.Report? = nil
        struct RoomCapture: Equatable { let capturedRoomData: Data; let usdzData: Data?; let usdzMeshData: Data? }
        static func == (a: HouseScanResult, b: HouseScanResult) -> Bool { a.structure.id == b.structure.id }
    }

    /// Result ready to be saved.
    struct ScanResult: Equatable {
        let scan: ScanInput
        let capturedRoomData: Data
        let usdzData: Data?
        let usdzMeshData: Data?
        static func == (a: ScanResult, b: ScanResult) -> Bool { a.scan.id == b.scan.id }
    }

    private(set) var state: State = .idle
    /// Prevents late camera-permission and processing callbacks from reviving a dismissed scan.
    private var active = false
    private(set) var cameraDiagnostic: String?
    private var cameraWatchdog: Task<Void,Never>?
    let mode: ScanMode
    static let radiatorPreferenceKey = "houseScan.detectRadiators"
    let detectsRadiators: Bool
    let capturePolicy:ArchitecturalCapturePolicy
    /// Rooms captured in house mode (shared world coordinate space).
    var persistence: CapturePersistence?
    private var pendingRoom: PersistedRoom?
    private var finishingHouse = false
    private var trackingStarted = false
    private let checkpointObserver = RoomCheckpointObserver()
    private var latestRoom: CapturedRoom?
    @ObservationIgnored private var roomLoop = RoomLoopProgress()
    private(set) var loopCompleted = false
    private(set) var inspectedElement:LiveElementInspection?
    private(set) var inspectionHint:String?
    func clearInspection() { inspectedElement = nil;inspectedReveal = nil;inspectedPatch = nil;inspectionHint = nil }
    func inspect(at point:CGPoint,size:CGSize,orientation:UIInterfaceOrientation) {
        guard state == .scanning,let room = latestRoom,let frame = arSession.currentFrame,
              frame.camera.trackingState == .normal,(-0.1...0.5).contains(ProcessInfo.processInfo.systemUptime-frame.timestamp),
              let ray = CaptureSurfacePoint.viewRay(point,size:size,orientation:orientation,frame:frame) else { return }
        let observed = CaptureSurfacePoint.tapped(point,size:size,orientation:orientation,session:arSession,scan:nil)?.point
        let scan = CapturedRoomAdapter.scanInput(from:room)
        if let element = LiveElementInspection.select(origin:ray.origin,direction:ray.direction,scan:scan,observed:observed) {
            inspectedElement = element;inspectionHint = nil;refreshInspectedReveal()
        } else { inspectionHint = "No detected element at this point" }
    }
    private let liveCoverage = LiveArchitecturalCoverage()
    private(set) var inspectedReveal: OpeningRevealReview?
    private(set) var inspectedPatch: WallPatchReview?
    private func refreshInspectedReveal() {
        inspectedPatch = inspectedElement.flatMap { liveCoverage.wallReviews[$0.id] }
        inspectedReveal = inspectedElement.flatMap { liveCoverage.reveals[$0.id] }
    }
    func revealSummary(captureID: UUID, scans: [ScanInput], house: House) -> OpeningRevealReview.Summary {
        StudioRecentColors.latest = (captureID, liveCoverage.palette)
        return .init(captureID: captureID, reviews: liveCoverage.reveals, scans: scans, house: house, wallReviews: liveCoverage.wallReviews)
    }
    private(set) var reviewEvidence:RoomReviewReadiness.Evidence?
    private(set) var coachingKey:String?
    var reviewStatus:RoomReviewReadiness.Status {
        let stable = arSession.currentFrame.map { if case .normal = $0.camera.trackingState { return true };return false } ?? false
        if loopCompleted && stable {
            return .init(ready:true,text:"Room loop complete",focusedFeature:nil,instruction:nil)
        }
        if var reviewEvidence {
            if coachingKey != nil { reviewEvidence.trackingStable = false }
            var status = RoomReviewReadiness.evaluate(reviewEvidence)
            status.ready = false;status.text = "Scanning"
            status.instruction = coachingKey
            return status
        }
        // RoomPlan alone does not establish ceiling/slope/window-edge coverage.
        // Until registered coverage evidence is available, never claim ready.
        return .init(ready:false,text:"Scanning",focusedFeature:nil,instruction:coachingKey)
    }

    /// Camera-only presentation progress. Never reconfigures RoomPlan or changes
    /// saved coverage evidence. The latest user rule makes green a loop milestone.
    func updateCapturePresentation() {
        guard state == .scanning,let frame = arSession.currentFrame else { return }
        let stable = frame.camera.trackingState == .normal
        if !stable {
            liveCoverage.invalidateIfTrackingLost(frame.camera.trackingState)
            if inspectedReveal != nil || inspectedPatch != nil { refreshInspectedReveal() }
        }
        let transform = frame.camera.transform,p = transform.columns.3,forward = transform.columns.2
        roomLoop.observe(position:.init(x:Double(p.x),y:Double(p.y),z:Double(p.z)),heading:atan2(Double(-forward.x),Double(-forward.z)),trackingStable:stable,hasRoomGeometry:latestRoom?.walls.isEmpty == false)
        if loopCompleted != roomLoop.completed { loopCompleted = roomLoop.completed }
        captureView.tintColor = loopCompleted ? .systemGreen : .systemOrange
    }

    private var checkpointPolicy = ScanCheckpointPolicy()
    private var checkpointTask: Task<Void,Never>?
    private var checkpointTicker: Task<Void,Never>?
    private var lastSnapshotAttempt = -Double.infinity
    private(set) var thermalState = ProcessInfo.processInfo.thermalState.rawValue
    private(set) var residentBytes: UInt64 = 0
    let arSession: ARSession
    let captureView:RoomCaptureView
    var captureSession:RoomCaptureSession { captureView.captureSession }
    private let delegateProxy = CaptureViewDelegateProxy()
    private var rawArchiveTask:Task<Void,Never>?
    private var resultTask:Task<Void,Never>?
    @ObservationIgnored private var resultGeneration = UUID()
    @ObservationIgnored private var pendingFinalData:CapturedRoomData?
    static var isSupported: Bool { RoomCaptureSession.isSupported }

    var prepareVoiceRecording = true
    private let audioOwner = UUID()

    init(mode: ScanMode = .room, arSession: ARSession = ARSession(),capturePolicy:ArchitecturalCapturePolicy = .init()) {
        self.mode = mode
        self.capturePolicy = capturePolicy
        detectsRadiators = mode == .house &&
            (UserDefaults.standard.object(forKey: Self.radiatorPreferenceKey) as? Bool ?? true)
        // Preserve the explicit session ownership used by the stable pre-change capture flow.
        let nativeView = RoomCaptureView(frame:.zero,arSession:arSession)
        self.captureView = nativeView
        // The native capture view owns the authoritative world. Its SDK may
        // substitute a session (notably on unsupported simulators); photos,
        // notes, coverage and radiators must read that same actual session.
        self.arSession = nativeView.captureSession.arSession
        captureView.isModelEnabled = true
        captureView.tintColor = .systemOrange
        delegateProxy.onResult = { [weak self] room,error in
            Task { @MainActor in self?.receive(room:room,error:error) }
        }
        captureView.delegate = delegateProxy
        checkpointObserver.onEnd = { [weak self] data,error in
            Task { @MainActor in self?.archiveNativeFinalData(data) }
        }
        checkpointObserver.onInstruction = { [weak self] instruction in
            Task { @MainActor in
                guard let self,self.active,self.state == .scanning else { return }
                switch instruction {
                case .normal:self.coachingKey = nil
                case .moveCloseToWall:self.coachingKey = "Move closer to the wall"
                case .moveAwayFromWall:self.coachingKey = "Move further from the wall"
                case .slowDown:self.coachingKey = "Move the device more slowly"
                case .turnOnLight:self.coachingKey = "Increase the room lighting"
                case .lowTexture:self.coachingKey = "Aim at a corner or another distinctive room feature"
                @unknown default:self.coachingKey = "Continue scanning visible architectural edges"
                }
            }
        }
        checkpointObserver.onUpdate = { [weak self] room in Task { @MainActor in
            guard let self,self.state == .scanning else { return }; self.latestRoom = room
            if let selected = self.inspectedElement,let updated = LiveElementInspection.element(selected.id,in:CapturedRoomAdapter.scanInput(from:room)) {
                self.inspectedElement = updated
            }
            if let frame = self.arSession.currentFrame {
                self.reviewEvidence = self.liveCoverage.update(room:room,frame:frame,size:self.captureView.bounds.size,orientation:self.captureView.window?.windowScene?.interfaceOrientation ?? .portrait)
                self.refreshInspectedReveal()
            }
            if self.loopCompleted,self.reviewEvidence?.features.contains(where:{$0.conflict}) == true {
                self.roomLoop.reset();self.loopCompleted = false
            }
            self.flushCheckpoint(.update)
        } }
    }

    /// Starts scan (requests camera permission if needed).
    func start() {
        guard !active else { return }
        active = true
        guard Self.isSupported else { active = false; state = .failed(.unsupportedDevice); return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted:
            active = false
            state = .failed(.cameraDenied)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    guard self.active else { return }
                    if granted { self.prepareAudioThenRun() } else { self.active = false; self.state = .failed(.cameraDenied) }
                }
            }
        default:
            prepareAudioThenRun()
        }
    }

    private func prepareAudioThenRun() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let allowed = self.prepareVoiceRecording ? await AVAudioApplication.requestRecordPermission() : false
            guard self.active else { return }
            if allowed {
                do { try CaptureAudioSession.acquire(self.audioOwner) }
                catch { UserDefaults.standard.set((error as NSError).code,forKey:"voice.captureAudioPrepareError") }
            }
            self.run()
        }
    }

    private func run() {
        liveCoverage.discardReveals()
        cameraDiagnostic = nil
        guard active else { return }
        if mode == .house && !trackingStarted {
            trackingStarted = true
            // Configure the shared session before RoomPlan starts. Never rerun it
            // from the passive radiator observer while RoomPlan is capturing.
            arSession.run(initialTrackingConfiguration())
        }
        var config = RoomCaptureSession.Configuration()
        config.isCoachingEnabled = true
        roomLoop.reset();loopCompleted = false;captureView.tintColor = .systemOrange
        clearInspection()
        state = .scanning
        resultGeneration = UUID()
        // Preserve RoomCaptureView's own delegate/renderer/final processing.
        if captureSession.delegate !== checkpointObserver {
            checkpointObserver.forward = captureSession.delegate
            captureSession.delegate = checkpointObserver
        }
        captureSession.run(configuration: config)
        checkpointTicker?.cancel()
        checkpointTicker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for:.seconds(1))
                guard !Task.isCancelled,let self else { return }
                self.flushCheckpoint(.update)
                guard self.state == .scanning,self.capturePolicy.meshRequested,
                      let room = self.latestRoom,let frame = self.arSession.currentFrame else { continue }
                // Copy bounded buffers before leaving the main actor. Never alter
                // RoomPlan's session configuration or its Finish-once lifecycle.
                let snapshot = TechnicalRoomMeshCollector.snapshot(frame:frame,alignmentVerified:true,maximumVertices:30_000,includeColors:false,maximumTriangles:60_000)
                let proposal = await Task.detached(priority:.utility) { ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true) }.value
                guard self.state == .scanning,!Task.isCancelled else { return }
                self.liveCoverage.envelope = ArchitecturalEnvelope(faces:proposal.faces)
                self.liveCoverage.meshInventoryComplete = !proposal.faces.isEmpty && !snapshot.truncated && proposal.rejectedComponents == 0
                self.reviewEvidence = self.liveCoverage.update(room:room,frame:frame,size:self.captureView.bounds.size,orientation:self.captureView.window?.windowScene?.interfaceOrientation ?? .portrait)
                self.refreshInspectedReveal()
            }
        }
        cameraWatchdog?.cancel()
        cameraWatchdog = Task { @MainActor [weak self] in
            try? await Task.sleep(for:.seconds(8))
            guard !Task.isCancelled,let self,self.active,self.state == .scanning,
                  self.arSession.currentFrame == nil else { return }
            self.cameraDiagnostic = "No camera frames received. Check camera access in Settings and close other camera views before reopening this scan."
        }
    }

    /// Builds configuration without starting a session. The immutable policy
    /// was captured on creation; changing Settings cannot rerun live tracking.
    func initialTrackingConfiguration() -> ARWorldTrackingConfiguration {
        let configuration = ARWorldTrackingConfiguration()
        for semantic:ARConfiguration.FrameSemantics in [.sceneDepth,.smoothedSceneDepth] where ARWorldTrackingConfiguration.supportsFrameSemantics(semantic) {
            configuration.frameSemantics.insert(semantic)
        }
        if capturePolicy.classifiedMeshEnabled(supported:ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)) {
            configuration.sceneReconstruction = .meshWithClassification
        }
        return configuration
    }

    /// One Finish stops RoomPlan; RoomBuilder processes the final raw result.
    /// In house mode, `ARSession` remains active for next room.
    func finish() {
        guard state == .scanning || state == .roomSaved else { return }
        clearInspection()
        finishingHouse = true
        if state == .roomSaved { state = .processing; finishHouse(); return }
        latestRoom = nil
        state = .processing
        if mode == .house { captureSession.stop(pauseARSession: false) } else { captureSession.stop() }
    }

    var tapGeometry: ScanInput? { latestRoom.map { CapturedRoomAdapter.scanInput(from: $0) } }
    var liveLevel: Int? { latestRoom?.story }
    var liveRoomID: UUID? { latestRoom?.identifier }
    func notePose() -> [Double]? {
        guard let frame = arSession.currentFrame else { return nil }
        return (0..<4).flatMap { c in (0..<4).map { Double(frame.camera.transform[c][$0]) } }
    }
    func noteSurface() -> TechnicalPoint3? {
        guard let point = CaptureSurfacePoint.center(session:arSession) else { return nil }
        guard let latestRoom else { return point }
        let scan = CapturedRoomAdapter.scanInput(from:latestRoom)
        var builder = FloorPlanBuilder(); builder.alignToLongestWall = false
        let room = builder.build(from:scan,name:"")
        guard room.floorOutlineSource != .boundsEstimate else { return point }
        let floor = StoryDetector.floorHeight(of:scan)
        let local = TechnicalPoint3(x:point.x,y:point.y-floor,z:point.z)
        let anchored = ScanNoteRegistration.contained(local,in:room)
        return .init(x:anchored.x,y:anchored.y+floor,z:anchored.z)
    }
    func flushCheckpoint(_ trigger:ScanCheckpointPolicy.Trigger) {
        guard active,state == .scanning,checkpointTask == nil,let room = latestRoom,let persistence else { return }
        let time = Date().timeIntervalSinceReferenceDate
        let sample = ScanCheckpointPolicy.Sample(time:time,geometry:room.walls.count+room.objects.count,bytes:persistence.snapshotBytes)
        guard trigger != .update || time-lastSnapshotAttempt >= checkpointPolicy.minimumSpacing else { return }
        lastSnapshotAttempt = time
        thermalState = ProcessInfo.processInfo.thermalState.rawValue
        residentBytes = 0
        #if os(iOS)
        residentBytes = CaptureMemory.residentBytes()
        #endif
        checkpointTask = Task { @MainActor [weak self] in
            defer { self?.checkpointTask = nil }
            do {
                let value = try await Task.detached(priority:.utility) {
                    try PersistedRoom(scan:CapturedRoomAdapter.scanInput(from:room),raw:CapturedRoomAdapter.encode(room),partial:true)
                }.value
                let actual = ScanCheckpointPolicy.Sample(time:time,geometry:sample.geometry,bytes:value.raw.count)
                guard self?.checkpointPolicy.shouldSave(actual,trigger:trigger) == true else { return }
                try await persistence.room(value)
                self?.checkpointPolicy.committed(.init(time:time,geometry:sample.geometry,bytes:value.raw.count))
            } catch { /* CapturePersistence exposes the failed write; never discard the draft. */ }
        }
    }
    func flushAndPause(_ trigger:ScanCheckpointPolicy.Trigger) async {
        await checkpointTask?.value; flushCheckpoint(trigger); await checkpointTask?.value
        await persistence?.state(.paused)
    }

    func roomDone() {
        guard mode == .house,state == .scanning else { return }
        clearInspection()
        latestRoom = nil
        finishingHouse = false; state = .processing
        captureSession.stop(pauseARSession:false)
    }
    private func saveWorldMapCandidate() {
        guard let persistence else { return }
        arSession.getCurrentWorldMap { map,_ in
            guard let map else { return }
            Task {
                do {
                    let data = try await Task.detached(priority:.utility) { try NSKeyedArchiver.archivedData(withRootObject:map,requiringSecureCoding:true) }.value
                    try await persistence.write(data,key:"world-map")
                } catch { await persistence.recordFailure(error) }
            }
        }
    }
    func nextRoom() { guard active,state == .roomSaved else { return }; run() }
    var canRetryFinish:Bool {
        guard active,resultTask == nil,case .failed = state else { return false }
        return pendingFinalData != nil || pendingRoom != nil || mode == .house
    }
    func retryFinish() {
        guard canRetryFinish,let persistence else { return }
        state = .processing; finishingHouse = true
        if let pendingFinalData,resultTask == nil { processFinalData(pendingFinalData,error:nil);return }
        let generation = resultGeneration
        resultTask = Task { [weak self] in
            do {
                if let pending = self?.pendingRoom {
                    try await persistence.room(pending)
                    guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                    self.pendingRoom = nil;self.pendingFinalData = nil
                    if self.mode == .room {
                        self.resultTask = nil
                        self.state = .finished(.init(scan:pending.scan,capturedRoomData:pending.raw,usdzData:nil,usdzMeshData:nil)); return
                    }
                }
                guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                self.resultTask = nil;self.finishHouse()
            } catch {
                guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                self.resultTask = nil;self.state = .failed(.storageFailed(error.localizedDescription))
            }
        }
    }

    private func finishHouse(finalRoom: CapturedRoom? = nil) {
        guard mode == .house,state == .processing,let persistence else { return }
        state = .merging
        // Match the stable continuous flow: final RoomBuilder processing has
        // finished, so release capture before StructureBuilder performs assembly.
        captureSession.stop()
        let generation = resultGeneration
        resultTask = Task { [weak self] in
            defer { if self?.resultGeneration == generation { self?.resultTask = nil } }
            do {
                await persistence.state(.finalizing)
                let snapshots = try await persistence.rooms()
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                let saved = snapshots.filter { !$0.partial && $0.scan.id != finalRoom?.identifier }
                var rooms = try await Task.detached(priority:.userInitiated) {
                    try saved.map { try JSONDecoder().decode(CapturedRoom.self,from:$0.raw) }
                }.value
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                // The normal one-Finish path hands Apple's final processed room
                // directly to StructureBuilder, as on November 23. Disk decoding
                // is reserved for previously completed rooms and explicit retry.
                if let finalRoom { rooms.append(finalRoom) }
                guard !rooms.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
                let structure = try await StructureBuilder(options:[.beautifyObjects]).capturedStructure(from:rooms)
                let input = CapturedStructureAdapter.structureInput(from:structure)
                let observationRecovery = await Task.detached(priority:.userInitiated) {
                    CaptureObservationRecovery.recover(input,snapshots:snapshots.filter(\.partial).map(\.scan)).1
                }.value
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                self?.receive(structure:structure,observationRecovery:observationRecovery)
            } catch {
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                await persistence.state(.failed)
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                self?.state = .failed(.scanFailed(Self.describe(error)))
            }
        }
    }

    func cancel() {
        flushCheckpoint(.pause)
        Task { await checkpointTask?.value; await persistence?.state(.paused) }
        active = false
        resultGeneration = UUID();resultTask?.cancel();resultTask = nil
        captureSession.stop()
        state = .failed(.scanCancelled)
    }

    func stop() {
        clearInspection()
        liveCoverage.discardReveals()
        checkpointTicker?.cancel(); checkpointTicker = nil
        cameraWatchdog?.cancel(); cameraWatchdog = nil
        rawArchiveTask?.cancel();rawArchiveTask = nil
        active = false
        if state == .scanning {
            captureSession.stop()
            state = .idle
        }
        // House capture keeps tracking alive between rooms; always release the camera on dismissal.
        arSession.pause()
        resultGeneration = UUID();resultTask?.cancel();resultTask = nil
        CaptureAudioSession.release(audioOwner)
    }

    // MARK: - RoomPlan Result

    /// Optional opaque recovery artifact. Native RoomCaptureView owns final
    /// RoomBuilder processing; archive encoding must never gate that callback.
    private func archiveNativeFinalData(_ data:CapturedRoomData) {
        guard active,state == .processing || state == .scanning,let persistence else { return }
        pendingFinalData = data
        let generation = resultGeneration
        rawArchiveTask?.cancel()
        rawArchiveTask = Task { [weak self] in
            do {
                let bytes = try await BackgroundWork.run { try JSONEncoder().encode(data) }
                guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                try await persistence.writeEncodedRecovery(bytes,key:"roomplan-final-"+generation.uuidString)
            } catch {
                guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                UserDefaults.standard.set((error as NSError).code,forKey:"scan.rawArchiveFailureCode")
                // The native completed room and normal checkpoints are still
                // written through their original durable save path.
                if !Self.canProcessAfterRawArchiveFailure(error) { persistence.recordFailure(error) }
            }
        }
    }

    private func processFinalData(_ data:CapturedRoomData,error:(any Error)?) {
        guard active,state == .processing || state == .scanning else { return }
        if state == .scanning || error != nil {
            guard resultTask == nil else { return }
            pendingFinalData = data
            state = .failed(.scanFailed(error.map(Self.describe) ?? "Room capture ended unexpectedly. The draft is retained; use Retry finishing."))
            let generation = resultGeneration,key = "roomplan-final-"+resultGeneration.uuidString
            resultTask = Task { [weak self] in
                defer { if self?.resultGeneration == generation { self?.resultTask = nil } }
                do { try await self?.persistence?.write(data,key:key) }
                catch {
                    guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                    self?.persistence?.recordFailure(error)
                }
            }
            return
        }
        guard state == .processing,resultTask == nil else { return }
        pendingFinalData = data
        let generation = resultGeneration
        resultTask = Task { @MainActor [weak self] in
            do {
                guard let persistence = self?.persistence else { throw CocoaError(.fileWriteUnknown) }
                // Preserve Apple's opaque raw session result before postprocess.
                // This is a draft artifact, not a native scan-format change.
                do { try await persistence.write(data,key:"roomplan-final-"+generation.uuidString) }
                catch {
                    // This SDK can fail to archive opaque RoomPlan data with
                    // NSCoderInvalidValueError even while live rooms are valid.
                    // Do not block RoomBuilder behind that optional recovery
                    // artifact. Ordinary storage/permission/full-disk errors
                    // still abort, and the final native room must save below.
                    guard Self.canProcessAfterRawArchiveFailure(error) else { throw error }
                    UserDefaults.standard.set((error as NSError).code,forKey:"scan.rawArchiveFailureCode")
                    self?.cameraDiagnostic = "Capture recovery is limited. Keep the final saved scan and review its contents."
                }
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                let room = try await RoomBuilder(options:[.beautifyObjects]).capturedRoom(from:data)
                guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                self.resultTask = nil;self.receive(room:room,error:nil)
            } catch {
                guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                self.resultTask = nil;self.receive(room:nil,error:error)
            }
        }
    }

    static func canProcessAfterRawArchiveFailure(_ error:Error) -> Bool {
        let value = error as NSError
        return value.domain == NSCocoaErrorDomain && value.code == CocoaError.Code.coderInvalidValue.rawValue
    }

    private func receive(room: CapturedRoom?, error: (any Error)?) {
        guard active else { return }
        if let error {
            UserDefaults.standard.set((error as NSError).domain,forKey:"scan.lastFailureDomain")
            UserDefaults.standard.set((error as NSError).code,forKey:"scan.lastFailureCode")
            let generation = resultGeneration
            resultTask = Task { [weak self] in
                defer { if self?.resultGeneration == generation { self?.resultTask = nil } }
                await self?.flushAndPause(.interruption)
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                self?.state = .failed(.scanFailed(Self.describe(error)))
            }
            return
        }
        guard state == .processing else { return }
        guard let room else { state = .failed(.scanFailed("no result")); return }
        if mode == .house {
            guard let persistence else { state = .failed(.storageFailed("Missing scan session")); return }
            let generation = resultGeneration
            resultTask = Task { [weak self] in
                await self?.checkpointTask?.value
                do {
                    let value = try await Task.detached(priority:.utility) {
                        let scan = CapturedRoomAdapter.scanInput(from:room)
                        return try PersistedRoom(scan:scan,raw:CapturedRoomAdapter.encode(room),partial:false,
                            thumbnail:PlanRenderer.thumbnailPNG(for:FloorPlanBuilder().build(from:scan,name:"")))
                    }.value
                    guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                    self?.pendingRoom = value
                    try await persistence.room(value)
                    guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                    self.pendingRoom = nil
                    self.pendingFinalData = nil
                    self.saveWorldMapCandidate()
                    self.resultTask = nil
                    self.latestRoom = nil
                    if self.finishingHouse { self.finishHouse(finalRoom:room) } else { self.state = .roomSaved }
                } catch {
                    guard let self,self.active,self.resultGeneration == generation,!Task.isCancelled else { return }
                    self.resultTask = nil;self.state = .failed(.storageFailed(error.localizedDescription))
                }
            }
            return
        }
        let generation = resultGeneration
        resultTask = Task { [weak self] in
            defer { if self?.resultGeneration == generation { self?.resultTask = nil } }
            await self?.checkpointTask?.value
            do {
                let result = try await Task.detached(priority:.utility) {
                    let data = try CapturedRoomAdapter.encode(room),scan = CapturedRoomAdapter.scanInput(from:room)
                    return ScanResult(scan:scan,capturedRoomData:data,usdzData:nil,usdzMeshData:nil)
                }.value
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                self?.pendingRoom = .init(scan:result.scan,raw:result.capturedRoomData,partial:false)
                if let value = self?.pendingRoom { try await self?.persistence?.room(value) }
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                self?.pendingRoom = nil
                self?.pendingFinalData = nil
                self?.state = .finished(result)
            } catch {
                guard self?.active == true,self?.resultGeneration == generation,!Task.isCancelled else { return }
                self?.state = .failed(.storageFailed(error.localizedDescription))
            }
        }
    }

    private func receive(structure: CapturedStructure,observationRecovery:CaptureObservationRecovery.Report? = nil) {
        guard active else { return }
        do {
            let data = try CapturedStructureAdapter.encode(structure)
            let usdz: Data? = nil // Optional exports are generated from saved geometry on demand.
            var rooms: [UUID: HouseScanResult.RoomCapture] = [:]
            for room in structure.rooms {
                rooms[room.identifier] = HouseScanResult.RoomCapture(capturedRoomData: try CapturedRoomAdapter.encode(room),
                                                                     usdzData: nil, usdzMeshData: nil)
            }
            let input = CapturedStructureAdapter.structureInput(from: structure)
            state = .finishedHouse(HouseScanResult(structure: input, capturedStructureData: data, usdzData: usdz, rooms: rooms,observationRecovery:observationRecovery?.surfaces.isEmpty == false ? observationRecovery : nil))
        } catch {
            state = .failed(.scanFailed(error.localizedDescription))
        }
    }

    /// User-friendly messages for common RoomPlan errors.
    static func describe(_ error: any Error) -> String {
        let text = String(describing: error)
        let known: [(String, String)] = [
            ("exceedSceneSizeLimit", "error.roomplan.tooLarge"),
            ("lowTexture", "error.roomplan.lowTexture"),
            ("deviceTooHot", "error.roomplan.tooHot"),
            ("worldTrackingFailure", "error.roomplan.trackingLost"),
            ("insufficientInput", "error.roomplan.insufficient"),
            ("deviceNotSupported", "error.unsupportedDevice"),
            ("invalidRoomLocation", "error.roomplan.invalidRoomLocation"),
            ("invalidInput", "error.roomplan.invalidInput"),
        ]
        if let (_, key) = known.first(where: { text.contains($0.0) }) {
            return String(localized: String.LocalizationValue(key), bundle: .main, locale: AppLanguage.locale)
        }
        return error.localizedDescription
    }
}

/// `RoomCaptureView` delegate. Protocol requires `NSCoding` (view is
/// archivable): stub implementation, object is never archived.
final class CaptureViewDelegateProxy: NSObject, RoomCaptureViewDelegate {
    var onResult: ((CapturedRoom?, (any Error)?) -> Void)?

    override init() { super.init() }
    required init?(coder: NSCoder) { nil }
    func encode(with coder: NSCoder) {}

    func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: (any Error)?) -> Bool {
        if let error { onResult?(nil, error); return false }
        return true
    }

    func captureView(didPresent processedResult: CapturedRoom, error: (any Error)?) {
        onResult?(processedResult, error)
    }
}
#endif
