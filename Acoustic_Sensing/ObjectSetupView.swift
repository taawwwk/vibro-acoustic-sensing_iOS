import SwiftUI
import PhotosUI

struct ObjectSetupView: View {
    @ObservedObject var session: SensingSession
    let onNext: () -> Void
    let onBack: () -> Void

    @State private var showSourceDialog = false
    @State private var showCamera = false
    @State private var showPhotoPicker = false
    @State private var photoPickerItem: PhotosPickerItem?

    private var isValid: Bool { session.photo != nil }

    var body: some View {
        Form {
            Section(header: Text("물체 사진")) {
                photoSection
            }

            Section(header: Text("물체 종류")) {
                Picker("종류", selection: $session.objectType) {
                    ForEach(kObjectTypes, id: \.self) { Text($0).tag($0) }
                }
            }

            Section(header: Text("예상 재질")) {
                Picker("재질", selection: $session.material) {
                    ForEach(kMaterialTypes, id: \.self) { Text($0).tag($0) }
                }
            }

            Section {
                HStack {
                    Button("← 이전") { onBack() }
                        .foregroundColor(.secondary)
                    Spacer()
                    Button("다음 →") { onNext() }
                        .foregroundColor(isValid ? .blue : .gray)
                        .disabled(!isValid)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .confirmationDialog("사진 선택", isPresented: $showSourceDialog) {
            Button("카메라로 촬영") { showCamera = true }
            Button("앨범에서 선택") { showPhotoPicker = true }
            Button("취소", role: .cancel) {}
        }
        .sheet(isPresented: $showCamera) {
            CameraPickerView(image: $session.photo)
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoPickerItem, matching: .images)
        .onChange(of: photoPickerItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run { session.photo = img }
                }
            }
        }
    }

    @ViewBuilder
    var photoSection: some View {
        if let photo = session.photo {
            VStack(spacing: 8) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 220)
                    .frame(maxWidth: .infinity)
                    .cornerRadius(10)

                Button("다시 촬영") { showSourceDialog = true }
                    .font(.caption)
            }
            .padding(.vertical, 6)
        } else {
            Button(action: { showSourceDialog = true }) {
                HStack {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "camera.circle.fill")
                            .font(.system(size: 48))
                        Text("물체 사진 촬영")
                            .font(.subheadline.bold())
                    }
                    .foregroundColor(.blue)
                    Spacer()
                }
                .padding(.vertical, 20)
            }
        }
    }
}

// MARK: - Camera Picker

struct CameraPickerView: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPickerView
        init(_ parent: CameraPickerView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.image = info[.originalImage] as? UIImage
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
