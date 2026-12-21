import AVFoundation
import SwiftUI
import Vision

/// iPhone camera → Vision hand landmarks → the shared HandGestureMachine.
///
/// Mirrors the macOS `GestureController`: the camera exists only while Gesture
/// mode (or onboarding practice) is on, a frame becomes 21 points, and the
/// frame is discarded immediately. Nothing is recorded or transmitted.
@MainActor
final class IOSHandCamera: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var pose: HandPose = .unknown
    @Published private(set) var lastEventText: String?
    @Published private(set) var errorText: String?

    var onGesture: ((HandGestureMachine.EventType) -> Void)?

    let worker = IOSHandCameraWorker()
    private var wired = false

    var session: AVCaptureSession { worker.session }

    var poseHint: String {
        switch pose {
        case .open: return "Open hand — ready"
        case .fist: return "Fist — holding"
        case .unknown: return "Show your hand to the camera"
        }
    }

    func start() {
        guard !isRunning else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            begin()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in granted ? self?.begin() : self?.deny() }
            }
        default:
            deny()
        }
    }

    func stop() {
        isRunning = false
        pose = .unknown
        worker.stop()
    }

    private func begin() {
        wireIfNeeded()
        errorText = nil
        isRunning = true
        worker.start()
    }

    private func deny() {
        isRunning = false
        errorText = "Camera access is off. Enable it in Settings → Aavija → Camera."
    }

    private func wireIfNeeded() {
        guard !wired else { return }
        wired = true
        worker.onPose = { [weak self] pose in
            Task { @MainActor in self?.pose = pose }
        }
        worker.onEvent = { [weak self] type in
            Task { @MainActor in
                guard let self else { return }
                self.lastEventText = type == .grab ? "GRAB ✊" : "RELEASE 🖐"
                self.onGesture?(type)
            }
        }
        worker.onError = { [weak self] message in
            Task { @MainActor in
                self?.errorText = message
                self?.isRunning = false
            }
        }
    }
}

final class IOSHandCameraWorker: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()

    var onPose: (@Sendable (HandPose) -> Void)?
    var onEvent: (@Sendable (HandGestureMachine.EventType) -> Void)?
    var onError: (@Sendable (String) -> Void)?

    private let videoQueue = DispatchQueue(label: "com.aartiq.aavija.ios-camera")
    private let visionQueue = DispatchQueue(label: "com.aartiq.aavija.ios-vision")
    private let machine = HandGestureMachine(grabOnFirstFist: true)

    private var isConfigured = false
    private var lastFrameAt: Double = 0
    private var lastHandAt: Double = 0

    func start() {
        videoQueue.async { [weak self] in
            guard let self, self.configureIfNeeded() else { return }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        videoQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning { self.session.stopRunning() }
            self.machine.reset()
        }
    }

    private func configureIfNeeded() -> Bool {
        if isConfigured { return true }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video)
        else {
            onError?("No camera found on this device.")
            return false
        }
        do {
            let input = try AVCaptureDeviceInput(device: device)
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.setSampleBufferDelegate(self, queue: visionQueue)

            session.beginConfiguration()
            session.sessionPreset = .vga640x480
            guard session.canAddInput(input), session.canAddOutput(output) else {
                session.commitConfiguration()
                onError?("This camera can't be used for gestures.")
                return false
            }
            session.addInput(input)
            session.addOutput(output)
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            session.commitConfiguration()
            isConfigured = true
            return true
        } catch {
            onError?("Could not open the camera: \(error.localizedDescription)")
            return false
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        if now - lastFrameAt < 0.1 { return }
        lastFrameAt = now
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 1
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
            guard let observation = request.results?.first else {
                if lastHandAt > 0, now - lastHandAt > 0.8 {
                    lastHandAt = 0
                    machine.reset()
                    onPose?(.unknown)
                }
                return
            }
            lastHandAt = now
            let recognized = try observation.recognizedPoints(.all)
            if let event = machine.onFrame(Self.points(from: recognized), at: now) {
                onEvent?(event.type)
            }
            onPose?(machine.currentPose)
        } catch {
            // One dropped Vision frame is normal; the next one usually works.
        }
    }

    private static let jointOrder: [VNHumanHandPoseObservation.JointName] = [
        .wrist,
        .thumbCMC, .thumbMP, .thumbIP, .thumbTip,
        .indexMCP, .indexPIP, .indexDIP, .indexTip,
        .middleMCP, .middlePIP, .middleDIP, .middleTip,
        .ringMCP, .ringPIP, .ringDIP, .ringTip,
        .littleMCP, .littlePIP, .littleDIP, .littleTip,
    ]

    private static func points(
        from recognized: [VNHumanHandPoseObservation.JointName: VNRecognizedPoint]
    ) -> [HandPoint?] {
        jointOrder.map { name in
            guard let point = recognized[name], point.confidence > 0.3 else { return nil }
            return HandPoint(x: Double(point.location.x), y: Double(point.location.y))
        }
    }
}

/// Live camera preview for SwiftUI.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
