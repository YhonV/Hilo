import SwiftUI
import AVFoundation

struct QuoteScannerView: View {
    let onText: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var canceled = false
    @State private var stage: Stage = .permission

    private enum Stage {
        case permission, camera, crop(UIImage), recognizing(UIImage), failure(String)
    }

    var body: some View {
        switch stage {
        case .permission:
            ProgressView().task { await checkCamera() }
        case .camera:
            CameraPickerView(
                onCapture: { stage = .crop($0) },
                onCancel: { dismiss() }
            )
            .ignoresSafeArea()
        case .crop(let photo):
            CropImageView(
                image: photo,
                onCancel: { stage = .camera },
                onCrop: { stage = .recognizing($0) }
            )
        case .recognizing(let crop):
            VStack(spacing: 24) {
                ProgressView("quote_scanning")
                Button("common_cancel") {
                    canceled = true
                    dismiss()
                }
            }
            .task {
                do {
                    let text = try await OCRService().extraerTexto(from: crop)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !canceled, !Task.isCancelled else { return }
                    guard !text.isEmpty else {
                        stage = .failure(String(localized: "quote_scan_error"))
                        return
                    }
                    onText(text)
                    dismiss()
                } catch {
                    if !canceled && !Task.isCancelled { stage = .failure(String(localized: "quote_scan_error")) }
                }
            }
        case .failure(let message):
            VStack(spacing: 20) {
                Text(message).multilineTextAlignment(.center)
                Button("common_retry") { stage = .permission }
                Button("common_close") { dismiss() }
            }
            .padding()
        }
    }

    private func checkCamera() async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            stage = .failure(String(localized: "quote_camera_unavailable"))
            return
        }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        guard !Task.isCancelled else { return }
        stage = granted ? .camera : .failure(String(localized: "quote_camera_permission"))
    }
}
