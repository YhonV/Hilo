import SwiftUI

struct ProfileView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(LibraryViewModel.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    @State private var avatar = ProfileAvatar()
    @State private var today = Calendar.current.startOfDay(for: .now)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HeaderProfileView(image: avatar.image)
                    if let id = auth.currentUser?.id {
                        if library.hasLoadedBooks(for: id) {
                            ProfileContents(userID: id, today: today)
                                .id(id)
                        } else if library.loadFailed {
                            Text("books_load_error_title").foregroundStyle(.secondary)
                        } else {
                            ProgressView().frame(minHeight: 140)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .background(alignment: .top) {
                ImageGradient(image: avatar.image, startPoint: .topLeading, endPoint: .bottomTrailing,
                              overlayOpacity: 0, saturation: 0.75)
                    .opacity(avatar.image == nil ? 0.13 : 0.35)
                    .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
                    .frame(height: 260)
                    .ignoresSafeArea(edges: .top)
            }
            .background(AppColors.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { ProfileSettingsMenu() } }
            .libraryData()
        }
        .task(id: "\(auth.currentUser?.id.uuidString ?? "")-\(auth.avatarRevision)") {
            guard let id = auth.currentUser?.id else { return }
            await avatar.load(userID: id, revision: auth.avatarRevision)
        }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { today = Calendar.current.startOfDay(for: .now) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            today = Calendar.current.startOfDay(for: .now)
        }
    }
}

private struct ProfileContents: View {
    @Environment(LibraryViewModel.self) private var library
    let userID: UUID
    let today: Date
    @State private var summary = ProfileReadingSummary(books: [])

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ProfileStatsLink(summary: summary)
            Divider()
            ProfileYearShelf(summary: summary)
            ProfileActivitySection(today: today)
            ProfilePersonalSections(userID: userID)
        }
        .onChange(of: library.revision, initial: true) { sync() }
        .onChange(of: today) { sync() }
    }

    private func sync() {
        summary = ProfileReadingSummary(books: library.userBooks, today: today)
    }
}

struct ProfileSectionTitle: View {
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.title2.bold()).multilineTextAlignment(.leading)
            Image(systemName: "chevron.right")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityAddTraits(.isHeader)
    }
}
