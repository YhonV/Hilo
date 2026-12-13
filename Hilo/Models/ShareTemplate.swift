import SwiftUI

struct ShareTemplateRecord: Decodable {
    let id: Int
    let name: String
    let config: ShareTemplateConfig
    let isDefault: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, config
        case isDefault = "is_default"
    }
}

struct ShareTemplateConfig: Decodable, Hashable {
    let type: String
    let colors: [String]?
    let imagePath: String?
    let overlayColor: String?
    let overlayOpacity: Double?
    let textColor: String?

    enum CodingKeys: String, CodingKey {
        case type, colors
        case imagePath = "image_path"
        case overlayColor = "overlay_color"
        case overlayOpacity = "overlay_opacity"
        case textColor = "text_color"
    }
}

struct ShareTemplateDefinition: Identifiable, Hashable {
    let id: Int
    let name: String
    let config: ShareTemplateConfig
    let isDefault: Bool
    let imageURL: URL?

    static func resolve(_ id: Int?, in catalog: [Self]) -> Self? {
        catalog.first { $0.id == id } ?? catalog.first { $0.isDefault } ?? catalog.first
    }

    var kind: String { config.type.lowercased() }

    var colors: [Color] {
        (config.colors ?? []).compactMap(Color.init(hexString:))
    }

    var backgroundColors: [Color] {
        colors.isEmpty ? CoverPalette.fallback : colors
    }

    var imageOverlay: Color {
        (config.overlayColor.flatMap(Color.init(hexString:)) ?? .black)
            .opacity(config.overlayOpacity ?? 0.2)
    }

    var title: String {
        switch name {
        case "Book colors": String(localized: "quote_template_book_colors")
        case "Warm paper": String(localized: "quote_template_paper")
        case "Midnight": String(localized: "quote_template_midnight")
        case "Terracotta": String(localized: "quote_template_clay")
        case "Ocean": String(localized: "quote_template_ocean")
        case "Sage": String(localized: "quote_template_sage")
        case "Paper texture": String(localized: "quote_template_paper_texture")
        case "Night texture": String(localized: "quote_template_night_texture")
        default: name.hasPrefix("quote_template_") ? String(localized: String.LocalizationValue(name)) : name
        }
    }

    var foregroundColor: Color {
        config.textColor.flatMap(Color.init(hexString:)) ?? .white
    }

    init(record: ShareTemplateRecord, imageURL: URL?) {
        id = record.id
        name = record.name
        config = record.config
        isDefault = record.isDefault
        self.imageURL = imageURL
    }
}

extension Color {
    nonisolated init?(hexString: String) {
        let normalized = hexString.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard normalized.count == 6, let value = Int(normalized, radix: 16) else { return nil }
        self.init(hex: value)
    }
}
