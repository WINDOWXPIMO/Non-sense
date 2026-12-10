import CoreVideo
import Foundation
import AVFoundation
import Vision
import CoreML
import Combine

struct DetectionBox: Identifiable {
    let id = UUID()
    let label: String
    let confidence: Float
    let rect: CGRect
    let category: String // "danger", "person_near", "person_far", "crosswalk", "paving", "other"
}

enum UserProfileMode: String, CaseIterable {
    case visual = "시각장애인용 (음성+진동)"
    case deafBlind = "시청각장애인용 (주파수+진동)"
}

final class VisionManager: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var detections: [DetectionBox] = []
    @Published var statusBanner = "모델 로딩 중..."
    @Published var userMode: UserProfileMode = .visual

    let session = AVCaptureSession()
    private let videoQueue = DispatchQueue(label: "vision.video.queue")
    private var frameCount = 0

    private var tactileModel: VNCoreMLModel?
    private var obstacleModel: VNCoreMLModel?
    private var crosswalkModel: VNCoreMLModel?

    override init() {
        super.init()
        loadModels()
        setupCamera()
    }

    private func loadModels() {
        tactileModel = loadCoreML(name: "tactile_paving")
        obstacleModel = loadCoreML(name: "yolo11n")
        crosswalkModel = loadCoreML(name: "crosswalk_traffic")

        var list: [String] = []
        if tactileModel != nil { list.append("점자블록") }
        if obstacleModel != nil { list.append("장애물") }
        if crosswalkModel != nil { list.append("횡단보도·신호등") }

        DispatchQueue.main.async {
            self.statusBanner = list.isEmpty ? "모델 없음" : "통합 인식 중 (\(list.joined(separator: " + ")))"
        }
    }

    private func loadCoreML(name: String) -> VNCoreMLModel? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mlmodelc"),
              let mlModel = try? MLModel(contentsOf: url) else { return nil }
        return try? VNCoreMLModel(for: mlModel)
    }

    private func setupCamera() {
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            DispatchQueue.main.async { self.statusBanner = "카메라 열기 실패" }
            session.commitConfiguration()
            return
        }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: videoQueue)

        if session.canAddOutput(output) {
            session.addOutput(output)
            if let conn = output.connection(with: .video), conn.isVideoRotationAngleSupported(90) {
                conn.videoRotationAngle = 90
            }
        }
        session.commitConfiguration()
        videoQueue.async { self.session.startRunning() }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        frameCount += 1
        if frameCount % 3 != 0 { return }

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])

        var requests: [VNRequest] = []
        var newBoxes: [DetectionBox] = []
        let group = DispatchGroup()

        if let tactileModel {
            group.enter()
            let req = VNCoreMLRequest(model: tactileModel) { req, _ in
                newBoxes.append(contentsOf: self.parse(req: req, source: "paving", threshold: 0.30))
                group.leave()
            }
            req.imageCropAndScaleOption = .scaleFill
            requests.append(req)
        }

        if let obstacleModel {
            group.enter()
            let req = VNCoreMLRequest(model: obstacleModel) { req, _ in
                newBoxes.append(contentsOf: self.parse(req: req, source: "yolo", threshold: 0.35))
                group.leave()
            }
            req.imageCropAndScaleOption = .scaleFill
            requests.append(req)
        }

        if let crosswalkModel {
            group.enter()
            let req = VNCoreMLRequest(model: crosswalkModel) { req, _ in
                newBoxes.append(contentsOf: self.parse(req: req, source: "crosswalk", threshold: 0.38))
                group.leave()
            }
            req.imageCropAndScaleOption = .scaleFill
            requests.append(req)
        }

        guard !requests.isEmpty else { return }
        try? handler.perform(requests)
        group.wait()

        evaluatePriorityAlerts(boxes: newBoxes)

        DispatchQueue.main.async {
            self.detections = newBoxes
        }
    }

    private func parse(req: VNRequest, source: String, threshold: Float) -> [DetectionBox] {
        guard let results = req.results as? [VNRecognizedObjectObservation] else { return [] }
        let vehicleSet: Set<String> = ["car", "motorcycle", "bicycle", "bus", "truck"]

        return results.compactMap { obs in
            guard let top = obs.labels.first, top.confidence >= threshold else { return nil }
            let b = obs.boundingBox
            let rect = CGRect(x: b.minX, y: 1.0 - b.maxY, width: b.width, height: b.height)
            let name = top.identifier.lowercased()

            let category: String
            if source == "paving" {
                category = "paving"
            } else if source == "crosswalk" {
                category = name.contains("r_signal") ? "danger" : "crosswalk"
            } else if name == "person" {
                category = rect.height >= 0.45 ? "person_near" : "person_far"
            } else if vehicleSet.contains(name) || name == "dog" || name == "suitcase" || name == "skateboard" {
                category = "danger"
            } else {
                category = "other"
            }

            return DetectionBox(label: top.identifier, confidence: top.confidence, rect: rect, category: category)
        }
    }

    private func sideText(_ midX: CGFloat) -> String {
        if midX < 0.30 { return "왼쪽" }
        if midX > 0.70 { return "오른쪽" }
        return "전방"
    }

    private func koreanObject(_ raw: String) -> String {
        switch raw.lowercased() {
        case "car": return "자동차"
        case "motorcycle": return "오토바이"
        case "bicycle": return "자전거"
        case "bus": return "버스"
        case "truck": return "트럭"
        case "dog": return "반려견"
        case "suitcase", "skateboard": return "바닥 장애물"
        default: return raw
        }
    }

    private func evaluatePriorityAlerts(boxes: [DetectionBox]) {
        var candidates: [AlertRequest] = []

        for box in boxes {
            let pan = Float((box.rect.midX - 0.5) * 2.0)
            let side = sideText(box.rect.midX)
            let lowerName = box.label.lowercased()
            let prox = Float(min(1.0, max(0.0, (box.rect.height - 0.25) / 0.55)))

            if lowerName.contains("r_signal") {
                candidates.append(AlertRequest(priority: 1, cue: "stop", label: "\(side) 빨간불", pan: pan, freq: 880, proximity: 0.9))
            } else if box.category == "danger" {
                let isVehicleNear = box.rect.height >= 0.25
                let isLowObstacleNear = box.rect.height < 0.28 && box.rect.maxY > 0.75
                if isVehicleNear || isLowObstacleNear {
                    let obj = isLowObstacleNear ? "바닥 장애물" : koreanObject(box.label)
                    let pVal: Float = isLowObstacleNear ? 0.95 : prox
                    candidates.append(AlertRequest(priority: 1, cue: "stop", label: "\(side) \(obj)", pan: pan, freq: 880, proximity: pVal))
                }
            } else if lowerName.contains("zebra") {
                candidates.append(AlertRequest(priority: 1, cue: "stop", label: "\(side) 횡단보도", pan: pan, freq: 740, proximity: max(0.5, prox)))
            } else if box.category == "person_near" {
                candidates.append(AlertRequest(priority: 2, cue: "stop", label: "\(side) 사람", pan: pan, freq: 620, proximity: prox))
            } else if lowerName.contains("g_signal") {
                candidates.append(AlertRequest(priority: 3, cue: "go", label: "\(side) 초록불", pan: pan, freq: 660, proximity: 0.4))
            } else if box.category == "paving", box.rect.maxY > 0.50 {
                if box.rect.midX < 0.30 {
                    candidates.append(AlertRequest(priority: 3, cue: "left", label: "왼쪽 점자블록", pan: -0.85, freq: 520, proximity: 0.4))
                } else if box.rect.midX > 0.70 {
                    candidates.append(AlertRequest(priority: 3, cue: "right", label: "오른쪽 점자블록", pan: 0.85, freq: 520, proximity: 0.4))
                }
            }
        }

        let shouldSpeak = (userMode == .visual)
        AudioHapticManager.shared.processAlerts(candidates, speak: shouldSpeak)
    }
}
