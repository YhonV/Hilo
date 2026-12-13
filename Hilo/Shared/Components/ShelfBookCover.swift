import SwiftUI

/// A single book treatment for Home and Library, including editions without artwork.
struct ShelfBookCover: View {
    let url: String?
    let title: String
    let authors: String
    let width: CGFloat

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 3) }

    var body: some View {
        ZStack {
            if let url, !url.isEmpty, let source = URL(string: url) {
                CachedBookImage(url: source) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if phase.error != nil {
                        binding
                    } else {
                        Color.secondary.opacity(0.12)
                    }
                }
            } else {
                binding
            }
        }
        .frame(width: width, height: width * 1.5)
        .overlay(alignment: .leading) {
            LinearGradient(
                colors: [.black.opacity(0.24), .white.opacity(0.13), .black.opacity(0.12), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: width * 0.075)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.primary.opacity(0.09), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.17), radius: 5, x: 1, y: 4)
        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
        .accessibilityHidden(true)
    }

    private var binding: some View {
        let ink = Color(red: 0.99, green: 0.90, blue: 0.73)
        let cloth = [Color(red: 0.40, green: 0.13, blue: 0.16),
                     Color(red: 0.13, green: 0.25, blue: 0.23),
                     Color(red: 0.16, green: 0.22, blue: 0.33)]
        let index = title.utf8.reduce(0) { ($0 + Int($1)) % cloth.count }
        return cloth[index].overlay {
            VStack(spacing: width * 0.08) {
                Text(authors.uppercased())
                    .font(.system(size: width * 0.072, weight: .semibold))
                    .tracking(width * 0.01)
                    .lineLimit(2)
                Rectangle().frame(width: width * 0.22, height: 0.7)
                Text(title)
                    .font(.system(size: width * 0.155, weight: .medium, design: .serif))
                    .lineLimit(5)
                Spacer(minLength: 0)
                Text(verbatim: "❧").font(.system(size: width * 0.19, design: .serif))
            }
            .minimumScaleFactor(0.65)
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .padding(.horizontal, width * 0.10)
            .padding(.vertical, width * 0.15)
            .padding(.leading, width * 0.035)
        }
    }
}

