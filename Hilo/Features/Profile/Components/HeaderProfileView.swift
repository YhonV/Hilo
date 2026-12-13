import SwiftUI

struct HeaderProfileView: View {
    @Environment(AuthViewModel.self) private var auth
    let image: UIImage?

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    ProfileAvatarPlaceholder(displayName: auth.currentUser?.displayName ?? "",
                                             username: auth.currentUser?.username ?? "")
                }
            }
            .frame(width: 84, height: 84)
            .clipShape(.rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(AppColors.background, lineWidth: 2))
            .padding(.bottom, 6)
            .accessibilityHidden(true)

            if let user = auth.currentUser {
                Text(user.displayName)
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(user.username)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if auth.isLoadingProfile {
                ProgressView("common_loading")
            }
            if auth.profileLoadFailed {
                Text("profile_load_error").font(.subheadline).foregroundStyle(.secondary)
                Button("common_retry") { Task { await auth.reloadCurrentUser() } }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

struct ProfileSettingsMenu: View {
    @Environment(AuthViewModel.self) private var auth

    private var privacyURL: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "HiloPrivacyPolicyURL") as? String,
              let url = URL(string: value), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    var body: some View {
        Menu {
            NavigationLink { EditProfileView() } label: {
                Label("profile_edit", systemImage: "person.crop.circle")
            }
            NavigationLink { ReadingRemindersView() } label: {
                Label("reminders_title", systemImage: "bell.badge")
            }
            if let privacyURL {
                Link(destination: privacyURL) {
                    Label("privacy_policy", systemImage: "hand.raised")
                }
            }
            Divider()
            NavigationLink { DeleteAccountView() } label: {
                Label("account_delete_title", systemImage: "person.crop.circle.badge.minus")
            }
            Button("profile_sign_out", role: .destructive) { Task { await auth.signOut() } }
        } label: {
            Label("profile_settings", systemImage: "gearshape")
        }
    }
}
