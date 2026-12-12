import SwiftUI

/// A local fallback that also remains visible while the profile photo loads.
struct ProfileAvatarPlaceholder: View {
    let displayName: String
    let username: String

    private var initials: String {
        let words = displayName.split(whereSeparator: { $0.isWhitespace })
        if let first = words.first {
            let last = words.count > 1 ? String(words.last!.prefix(1)) : ""
            return (String(first.prefix(1)) + last).uppercased()
        }
        let handle = username.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "@"))
        return String(handle.prefix(1)).uppercased()
    }

    var body: some View {
        ZStack {
            AppColors.background
            LinearGradient(
                colors: [AppColors.accent.opacity(0.08), AppColors.accent.opacity(0.20)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if initials.isEmpty {
                Image(systemName: "book.closed")
                    .font(.system(size: 36, weight: .regular))
                    .foregroundStyle(AppColors.accent)
            } else {
                Text(initials)
                    .font(.system(size: 42, weight: .semibold, design: .default))
                    .foregroundStyle(AppColors.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(16)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityHidden(true)
    }
}
