import SwiftUI

enum AppStep {
    case studentInfo, objectSetup, sensing, review
}

struct ContentView: View {
    @StateObject private var session = SensingSession()
    @State private var step: AppStep = .studentInfo

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                StepIndicator(current: stepIndex)
                    .padding(.horizontal)
                    .padding(.top, 8)

                Group {
                    switch step {
                    case .studentInfo:
                        StudentInfoView(session: session) {
                            step = .objectSetup
                        }
                    case .objectSetup:
                        ObjectSetupView(
                            session: session,
                            onNext: { step = .sensing },
                            onBack: { step = .studentInfo }
                        )
                    case .sensing:
                        SensingView(
                            session: session,
                            onComplete: { step = .review },
                            onBack: { step = .objectSetup }
                        )
                    case .review:
                        ReviewView(
                            session: session,
                            onUploadSuccess: {
                                session.resetForNextCollection()
                                step = .studentInfo
                            },
                            onRetry: { step = .sensing }
                        )
                    }
                }
            }
            .navigationTitle("Acoustic Sensing")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var stepIndex: Int {
        switch step {
        case .studentInfo: return 0
        case .objectSetup: return 1
        case .sensing:     return 2
        case .review:      return 3
        }
    }
}

// MARK: - Step Indicator

struct StepIndicator: View {
    let current: Int
    private let labels = ["정보", "물체", "수집", "검토"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<labels.count, id: \.self) { i in
                Circle()
                    .fill(i <= current ? Color.blue : Color.gray.opacity(0.3))
                    .frame(width: 28, height: 28)
                    .overlay(
                        Text("\(i + 1)")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                    )
                    .overlay(
                        Text(labels[i])
                            .font(.system(size: 10))
                            .foregroundColor(i <= current ? .blue : .secondary)
                            .offset(y: 20)
                    )

                if i < labels.count - 1 {
                    Rectangle()
                        .fill(i < current ? Color.blue : Color.gray.opacity(0.3))
                        .frame(height: 2)
                }
            }
        }
        .padding(.bottom, 16)
    }
}

// MARK: - StudentInfoView

struct StudentInfoView: View {
    @ObservedObject var session: SensingSession
    let onNext: () -> Void

    private var isValid: Bool {
        !session.studentName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !session.studentID.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        Form {
            Section {
                Text("음향 감지 데이터 수집 앱입니다.\n수집된 데이터는 연구 목적으로만 사용됩니다.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 4)
            }

            Section(header: Text("수집자 정보")) {
                HStack {
                    Text("이름")
                    Spacer()
                    TextField("홍길동", text: $session.studentName)
                        .multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("학번")
                    Spacer()
                    TextField("20210001", text: $session.studentID)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
            }

            Section {
                Button("다음 단계 →") { onNext() }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .foregroundColor(isValid ? .blue : .gray)
                    .disabled(!isValid)
            }
        }
        .navigationBarBackButtonHidden(true)
    }
}

#Preview {
    ContentView()
}
