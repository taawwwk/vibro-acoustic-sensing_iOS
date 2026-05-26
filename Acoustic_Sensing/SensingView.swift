import SwiftUI

struct SensingView: View {
    @ObservedObject var session: SensingSession
    let onComplete: () -> Void
    let onBack: () -> Void

    @StateObject private var hapticManager = HapticManager()
    @StateObject private var recorderManager = RecorderManager()

    @State private var phase: Phase = .ready
    @State private var countdown: Int = 3
    @State private var progress: Double = 0
    @State private var errorMessage: String? = nil
    @State private var sensingTimer: Timer? = nil
    @State private var waveformPulse = false

    enum Phase { case ready, countdown, sensing, done, error }

    var body: some View {
        VStack(spacing: 24) {
            instructionCard
                .padding(.horizontal)

            Spacer()

            switch phase {
            case .ready:     readyContent
            case .countdown: countdownContent
            case .sensing:   sensingContent
            case .done:      doneContent
            case .error:     errorContent
            }

            Spacer()

            if phase == .ready {
                Button("← 이전") { onBack() }
                    .foregroundColor(.secondary)
                    .padding(.bottom)
            }
        }
        .navigationBarBackButtonHidden(phase != .ready)
        .onDisappear {
            sensingTimer?.invalidate()
        }
    }

    // MARK: - Sub-views

    var instructionCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("수집 방법", systemImage: "info.circle.fill")
                .font(.headline)
            Text("핸드폰 뒷면을 물체에 밀착시킨 후 시작 버튼을 누르세요.")
            Text("10초 동안 진동이 발생하며 음향이 자동 녹음됩니다.")
        }
        .font(.subheadline)
        .padding()
        .background(Color.blue.opacity(0.08))
        .cornerRadius(12)
    }

    var readyContent: some View {
        VStack(spacing: 20) {
            Button(action: startCountdown) {
                VStack(spacing: 14) {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 80))
                    Text("수집 시작")
                        .font(.title2.bold())
                }
                .foregroundColor(.white)
                .frame(width: 200, height: 200)
                .background(hapticManager.supportsHaptics ? Color.blue : Color.gray)
                .clipShape(Circle())
                .shadow(color: .blue.opacity(0.3), radius: 12)
            }
            .disabled(!hapticManager.supportsHaptics)

            if !hapticManager.supportsHaptics {
                Text("이 기기는 햅틱을 지원하지 않습니다")
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }

    var countdownContent: some View {
        Text("\(countdown)")
            .font(.system(size: 120, weight: .bold, design: .rounded))
            .foregroundColor(.orange)
            .monospacedDigit()
    }

    var sensingContent: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle()
                    .stroke(Color.blue.opacity(0.15), lineWidth: 10)
                    .frame(width: 170, height: 170)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 170, height: 170)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: progress)

                VStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.system(size: 30))
                        .foregroundColor(.blue)
                        .scaleEffect(waveformPulse ? 1.25 : 0.85)
                        .animation(
                            .easeInOut(duration: 0.5).repeatForever(autoreverses: true),
                            value: waveformPulse
                        )

                    Text(String(format: "%.0f", progress * 10))
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("/ 10초")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .onAppear { waveformPulse = true }

            Text("기기를 물체에 유지해 주세요")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }

    var doneContent: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundColor(.green)
            Text("수집 완료!")
                .font(.title.bold())
            Text("데이터를 검토해 주세요.")
                .foregroundColor(.secondary)
            Button("검토하기 →") { onComplete() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
    }

    var errorContent: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            Text("오류 발생")
                .font(.title2.bold())
            Text(errorMessage ?? "알 수 없는 오류")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button("다시 시도") {
                phase = .ready
                errorMessage = nil
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Logic

    private func startCountdown() {
        phase = .countdown
        countdown = 3
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            if countdown > 1 {
                countdown -= 1
            } else {
                timer.invalidate()
                startSensing()
            }
        }
    }

    private func startSensing() {
        session.prepareTimestamp()
        let sanitize = { (s: String) in s.replacingOccurrences(of: "/", with: "-") }
        let fileName = "\(session.studentID)_\(sanitize(session.objectType))_\(sanitize(session.material))_\(session.recordingTimestamp)"

        // 1. 햅틱 엔진을 먼저 warm-up — 녹음 세션 활성화 이전에 엔진 오디오 세션 확보
        try? hapticManager.warmUp()

        // 2. 녹음 시작
        guard let url = recorderManager.startRecording(fileName: fileName) else {
            phase = .error
            errorMessage = "마이크 권한이 없거나 녹음을 시작할 수 없습니다."
            return
        }
        session.audioURL = url
        phase = .sensing
        progress = 0

        // 3. 햅틱 재생 (engine.start() 없이)
        do {
            try hapticManager.playPattern(from: makeSweepJSON())
        } catch {
            recorderManager.stopRecording()
            session.audioURL = nil
            phase = .error
            errorMessage = "햅틱 재생 실패: \(error.localizedDescription)"
            return
        }

        let startTime = Date()
        let totalDuration = 10.0
        sensingTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(startTime)
            progress = min(elapsed / totalDuration, 1.0)
            if elapsed >= totalDuration + 0.5 {
                timer.invalidate()
                recorderManager.stopRecording()
                phase = .done
            }
        }
    }

    private func makeSweepJSON() -> String {
        """
        {
            "Version": 1.0,
            "Pattern": [
                {
                    "Event": {
                        "Time": 0.0,
                        "EventType": "HapticContinuous",
                        "EventDuration": 10.0,
                        "EventParameters": [
                            {"ParameterID": "HapticIntensity", "ParameterValue": 1.0},
                            {"ParameterID": "HapticSharpness", "ParameterValue": 1.0}
                        ]
                    }
                },
                {
                    "ParameterCurve": {
                        "ParameterID": "HapticIntensityControl",
                        "Time": 0.0,
                        "ParameterCurveControlPoints": [
                            {"Time": 0.0, "ParameterValue": 0.2},
                            {"Time": 10.0, "ParameterValue": 1.0}
                        ]
                    }
                }
            ]
        }
        """
    }
}
