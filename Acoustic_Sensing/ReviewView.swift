import SwiftUI
import AVFoundation

// MARK: - ReviewView

struct ReviewView: View {
    @ObservedObject var session: SensingSession
    let onUploadSuccess: () -> Void
    let onRetry: () -> Void

    @State private var waveformSamples: [Float] = []
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var playbackProgress: Double = 0
    @State private var playbackTimer: Timer?
    @State private var uploadState: UploadState = .idle

    enum UploadState { case idle, uploading, success, failure(String) }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                photoSection
                metadataCard
                waveformCard
                actionSection
            }
            .padding()
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                loadWaveform()
                setupAudioPlayer()
            }
        }
        .onDisappear {
            stopPlayback()
        }
    }

    // MARK: - Sections

    @ViewBuilder
    var photoSection: some View {
        if let photo = session.photo {
            Image(uiImage: photo)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 240)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                )
        }
    }

    var metadataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("수집 정보", systemImage: "doc.text.fill")
                .font(.headline)
            Divider()
            infoRow("수집자", "\(session.studentName) (\(session.studentID))")
            infoRow("물체", session.objectType)
            infoRow("재질", session.material)
            infoRow("시각", session.recordingTimestamp)
        }
        .padding()
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }

    var waveformCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("녹음 파형", systemImage: "waveform")
                    .font(.headline)
                Spacer()
                Button(action: togglePlayback) {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 36))
                        .foregroundColor(audioPlayer == nil ? .gray : .blue)
                }
                .disabled(audioPlayer == nil)
            }

            if waveformSamples.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("파형 로딩 중...").font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                WaveformView(samples: waveformSamples, progress: playbackProgress)
                    .frame(height: 80)
                    .cornerRadius(8)
            }
        }
        .padding()
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }

    @ViewBuilder
    var actionSection: some View {
        switch uploadState {
        case .idle:
            VStack(spacing: 12) {
                Button(action: upload) {
                    Label("서버에 전송", systemImage: "icloud.and.arrow.up.fill")
                        .bold()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                Button(action: { stopPlayback(); onRetry() }) {
                    Label("다시 수집", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red.opacity(0.08))
                        .foregroundColor(.red)
                        .cornerRadius(12)
                }
            }

        case .uploading:
            HStack(spacing: 12) {
                ProgressView()
                Text("서버에 전송 중...")
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.gray.opacity(0.1))
            .cornerRadius(12)

        case .success:
            VStack(spacing: 16) {
                Label("전송 완료!", systemImage: "checkmark.circle.fill")
                    .font(.title3.bold())
                    .foregroundColor(.green)
                Button(action: {
                    stopPlayback()
                    deleteLocalFiles()
                    onUploadSuccess()
                }) {
                    Text("새 데이터 수집")
                        .bold()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
            }

        case .failure(let msg):
            VStack(spacing: 12) {
                Label("전송 실패", systemImage: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)
                    .font(.headline)
                Text(msg)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                Button(action: upload) {
                    Text("다시 시도")
                        .bold()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
            }
            .padding()
            .background(Color.red.opacity(0.05))
            .cornerRadius(12)
        }
    }

    // MARK: - Helpers

    func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 50, alignment: .leading)
            Text(value).bold()
            Spacer()
        }
        .font(.subheadline)
    }

    // MARK: - Audio

    private func loadWaveform() {
        guard let url = session.audioURL else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let samples = WaveformLoader.load(from: url, sampleCount: 200)
            DispatchQueue.main.async { waveformSamples = samples }
        }
    }

    private func setupAudioPlayer() {
        guard let url = session.audioURL else { return }
        audioPlayer = try? AVAudioPlayer(contentsOf: url)
        audioPlayer?.prepareToPlay()
    }

    private func togglePlayback() {
        guard let player = audioPlayer else { return }
        if isPlaying {
            stopPlayback()
        } else {
            player.currentTime = 0
            player.play()
            isPlaying = true
            playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
                guard let p = audioPlayer else { return }
                if p.isPlaying {
                    playbackProgress = p.duration > 0 ? p.currentTime / p.duration : 0
                } else {
                    stopPlayback()
                }
            }
        }
    }

    private func stopPlayback() {
        audioPlayer?.pause()
        audioPlayer?.currentTime = 0
        isPlaying = false
        playbackProgress = 0
        playbackTimer?.invalidate()
        playbackTimer = nil
    }

    // MARK: - Upload

    private func upload() {
        guard let audioURL = session.audioURL else {
            uploadState = .failure("오디오 파일 없음")
            return
        }
        guard let photo = session.photo,
              let photoData = photo.jpegData(compressionQuality: 0.85) else {
            uploadState = .failure("사진 데이터 없음")
            return
        }

        uploadState = .uploading

        let photoURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("photo_\(session.recordingTimestamp).jpg")
        try? photoData.write(to: photoURL)

        let metadata: [String: String] = [
            "student_name": session.studentName,
            "student_id":   session.studentID,
            "object_type":  session.objectType,
            "material":     session.material,
            "timestamp":    session.recordingTimestamp,
            "os":           session.os
        ]

        UploadService.upload(metadata: metadata, audioURL: audioURL, photoURL: photoURL) { result in
            DispatchQueue.main.async {
                try? FileManager.default.removeItem(at: photoURL)
                switch result {
                case .success:           uploadState = .success
                case .failure(let err):  uploadState = .failure(err.localizedDescription)
                }
            }
        }
    }

    private func deleteLocalFiles() {
        if let url = session.audioURL { try? FileManager.default.removeItem(at: url) }
    }
}

// MARK: - WaveformView

struct WaveformView: View {
    let samples: [Float]
    var progress: Double = 0

    var body: some View {
        Canvas { context, size in
            let barWidth = size.width / CGFloat(samples.count)
            let midY = size.height / 2
            let playedX = size.width * CGFloat(progress)

            for (i, sample) in samples.enumerated() {
                let x = CGFloat(i) * barWidth
                let barH = max(CGFloat(sample) * midY, 2)
                let rect = CGRect(x: x + 0.5,
                                  y: midY - barH,
                                  width: max(barWidth - 1, 1),
                                  height: barH * 2)
                let color: Color = x < playedX ? .blue : .blue.opacity(0.3)
                context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color))
            }
        }
        .background(Color(UIColor.tertiarySystemGroupedBackground))
    }
}

// MARK: - WaveformLoader

enum WaveformLoader {
    static func load(from url: URL, sampleCount: Int) -> [Float] {
        guard let file = try? AVAudioFile(forReading: url) else { return [] }
        let frameCount = AVAudioFrameCount(file.length)
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: frameCount) else { return [] }
        try? file.read(into: buffer)
        guard let channelData = buffer.floatChannelData?[0] else { return [] }

        let total = Int(buffer.frameLength)
        let bucket = max(1, total / sampleCount)
        var result: [Float] = []
        result.reserveCapacity(sampleCount)

        for i in 0..<sampleCount {
            let start = i * bucket
            let end = min(start + bucket, total)
            guard start < end else { break }
            var peak: Float = 0
            for j in start..<end { peak = max(peak, abs(channelData[j])) }
            result.append(peak)
        }

        if let maxVal = result.max(), maxVal > 0 {
            result = result.map { $0 / maxVal }
        }
        return result
    }
}

// MARK: - UploadService

enum UploadService {
    static func upload(
        metadata: [String: String],
        audioURL: URL,
        photoURL: URL,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let serverURL = URL(string: kServerURL) else {
            completion(.failure(makeError("잘못된 서버 URL")))
            return
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: serverURL)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)",
                         forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60

        var body = Data()

        if let jsonData = try? JSONSerialization.data(withJSONObject: metadata, options: .prettyPrinted) {
            body.append(multipartPart(name: "metadata", filename: "metadata.json",
                                      mime: "application/json", data: jsonData, boundary: boundary))
        }
        if let audioData = try? Data(contentsOf: audioURL) {
            body.append(multipartPart(name: "audio", filename: audioURL.lastPathComponent,
                                      mime: "audio/wav", data: audioData, boundary: boundary))
        }
        if let photoData = try? Data(contentsOf: photoURL) {
            body.append(multipartPart(name: "photo", filename: photoURL.lastPathComponent,
                                      mime: "image/jpeg", data: photoData, boundary: boundary))
        }
        if let closing = "--\(boundary)--\r\n".data(using: .utf8) { body.append(closing) }
        request.httpBody = body

        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error { completion(.failure(error)); return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            if (200...299).contains(status) {
                completion(.success(()))
            } else {
                completion(.failure(makeError("서버 오류 (HTTP \(status))")))
            }
        }.resume()
    }

    private static func multipartPart(name: String, filename: String,
                                       mime: String, data: Data, boundary: String) -> Data {
        var part = Data()
        func a(_ s: String) { if let d = s.data(using: .utf8) { part.append(d) } }
        a("--\(boundary)\r\n")
        a("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n")
        a("Content-Type: \(mime)\r\n\r\n")
        part.append(data)
        a("\r\n")
        return part
    }

    private static func makeError(_ message: String) -> NSError {
        NSError(domain: "UploadService", code: -1,
                userInfo: [NSLocalizedDescriptionKey: message])
    }
}
