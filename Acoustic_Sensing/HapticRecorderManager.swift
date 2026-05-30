import AVFoundation
internal import Combine
import CoreHaptics

class HapticManager: ObservableObject {
    private var engine: CHHapticEngine?

    var supportsHaptics: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            engine = try CHHapticEngine()
            try engine?.start()
            engine?.resetHandler = { [weak self] in
                try? self?.engine?.start()
            }
        } catch {
            print("Haptic engine init failed: \(error)")
        }
    }

    func warmUp() {
        try? engine?.start()
    }

    // engine.start()를 호출하지 않음 — 녹음 세션 방해 방지
    func playPattern(from jsonString: String) throws {
        guard let engine else {
            throw NSError(domain: "HapticManager", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Haptic engine을 초기화할 수 없습니다"])
        }
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("sensing_pattern.ahap")
        try jsonString.write(to: tempURL, atomically: true, encoding: .utf8)
        let pattern = try CHHapticPattern(contentsOf: tempURL)
        let player = try engine.makePlayer(with: pattern)
        try player.start(atTime: CHHapticTimeImmediate)
    }
}

class RecorderManager: NSObject, ObservableObject, AVAudioRecorderDelegate {
    private var audioRecorder: AVAudioRecorder?
    @Published var isRecording = false

    func startRecording(fileName: String) -> URL? {
        let docDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = docDir.appendingPathComponent("\(fileName).wav")

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 48000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false
        ]

        do {
            let avSession = AVAudioSession.sharedInstance()
            try avSession.setCategory(.playAndRecord, mode: .measurement,
                                      options: [.defaultToSpeaker, .allowBluetoothHFP])
            try avSession.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try avSession.setActive(true)
            audioRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.record()
            isRecording = true
            return fileURL
        } catch {
            print("Recording start failed: \(error)")
            return nil
        }
    }

    func stopRecording() {
        audioRecorder?.stop()
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
