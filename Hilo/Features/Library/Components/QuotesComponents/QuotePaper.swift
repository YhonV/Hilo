import SwiftUI

/// Shared by saved quotes and the editor so changes in color, type and contrast are visible before saving.
struct QuotePaper<Actions: View>: View {
    let quote: Quote
    let template: ShareTemplateDefinition?
    let showsSource: Bool
    @ViewBuilder let actions: () -> Actions
    @State private var expanded = false

    private var metadata: String {
        let page = quote.pageNumber.map { String(format: String(localized: "reading_page_number"), $0) }
        return [page, quote.formattedDate].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        let preview = quote.preview
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                Image(systemName: "quote.opening")
                    .font(.title2.weight(.semibold))
                    .accessibilityHidden(true)
                Spacer()
                actions()
            }
            .buttonStyle(.plain)

            Text(verbatim: expanded ? quote.fullText : preview.text)
                .font(.system(preview.text.count > 90 ? .title3 : .title2, design: .serif, weight: .medium))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)

            if preview.isTruncated {
                Button(expanded ? String(localized: "show_less") : String(localized: "show_more")) {
                    expanded.toggle()
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.plain)
                .frame(minHeight: 44)
            }

            VStack(alignment: .leading, spacing: 4) {
                if showsSource { Text(quote.sourceTitle).font(.subheadline.weight(.semibold)) }
                if !metadata.isEmpty {
                    Text(metadata).font(.footnote).opacity(0.9)
                }
            }
            .padding(.top, 6)
        }
        .foregroundStyle(template?.foregroundColor ?? Color.primary)
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if let template {
                QuoteTemplateBackground(template: template, coverURL: quote.coverURL)
            } else {
                AppColors.accentSurface
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct QuoteTemplateBackground: View {
    let template: ShareTemplateDefinition
    let coverURL: String?

    var body: some View {
        switch template.kind {
        case "cover_dynamic":
            CoverMetalBackground(coverURL: coverURL)
        case "image":
            CachedBookImage(url: template.imageURL, detail: true) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                        .overlay(template.imageOverlay)
                } else {
                    gradient
                }
            }
        default:
            gradient
        }
    }

    private var gradient: some View {
        LinearGradient(colors: template.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
