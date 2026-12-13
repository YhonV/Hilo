import SwiftUI
import Photos
import UIKit
import Nuke

struct LibraryQuoteHighlightCard: View {
    let quote: Quote
    let template: ShareTemplateDefinition?
    let showsSource: Bool
    let editTemplate: () -> Void
    @State private var sharePayload: ShareableQuoteImage?
    @State private var saveMessage: String?

    var body: some View {
        QuotePaper(quote: quote, template: template, showsSource: showsSource) {
            Button(action: editTemplate) {
                Image(systemName: "paintbrush")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("quote_edit_template")
            .accessibilityIdentifier("quote.edit.\(quote.id)")
            Menu {
                Button {
                    Task {
                        if let image = await makeShareImage() {
                            AppHaptics.action()
                            sharePayload = ShareableQuoteImage(image: image)
                        } else {
                            saveMessage = String(localized: "quote_save_image_error")
                        }
                    }
                } label: {
                    Label("quote_share", systemImage: "square.and.arrow.up")
                }
                Button {
                    Task { await saveImageToPhotos() }
                } label: {
                    Label("quote_save_image", systemImage: "arrow.down.to.line.compact")
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("quote_share")
            .disabled(template == nil)
        }
        .sheet(item: $sharePayload) { payload in
            QuoteShareSheet(image: payload.image)
        }
        .alert(String(localized: "quote_share"), isPresented: Binding(get: {
            saveMessage != nil
        }, set: { visible in
            if !visible { saveMessage = nil }
        })) {
            Button(String(localized: "common_close"), role: .cancel) {}
        } message: {
            Text(saveMessage ?? "")
        }
    }

    private func makeShareImage() async -> UIImage? {
        guard let template else { return nil }
        let image = await loadCoverImage()
        let templateImage = await loadTemplateImage()
        let palette = await CoverPalette.colors(for: quote.coverURL)
        let pageText = quote.pageNumber.map {
            String(format: String(localized: "reading_page_number"), $0)
        }
        let content = QuoteShareCardView(
            quoteText: quote.fullText,
            sourceTitle: quote.sourceTitle,
            formattedDate: quote.formattedDate,
            pageText: pageText,
            coverImage: image,
            templateImage: templateImage,
            template: template,
            palette: palette
        )
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        return renderer.uiImage
    }

    private func loadCoverImage() async -> UIImage? {
        guard let coverURL = quote.coverURL else { return nil }
        if let image = BookCoverSource.cachedImage(coverURL) { return image }
        return try? await ImagePipeline.shared.image(for: BookCoverSource.request(coverURL))
    }

    private func loadTemplateImage() async -> UIImage? {
        guard let url = template?.imageURL else { return nil }
        return try? await ImagePipeline.shared.image(for: BookCoverSource.request(url.absoluteString, detail: true))
    }

    private func saveImageToPhotos() async {
        guard let image = await makeShareImage() else {
            AppHaptics.error()
            saveMessage = String(localized: "quote_save_image_error")
            return
        }

        let authorization = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard authorization == .authorized || authorization == .limited else {
            AppHaptics.warning()
            saveMessage = String(localized: "quote_photos_permission_error")
            return
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
            AppHaptics.success()
            saveMessage = String(localized: "quote_save_image_success")
        } catch {
            AppHaptics.error()
            saveMessage = String(localized: "quote_save_image_error")
        }
    }
}

private struct ShareableQuoteImage: Identifiable {
    let image: UIImage
    let id = UUID()
}
