//
//  ProfileView.swift
//  Hilo
//
//  Created by Yhon Vivas on 24-02-26.
//

import SwiftUI

struct ProfileView: View {
    @State private var showsQuotesGrid = false
    @Environment(AuthViewModel.self) private var authViewModel
    
    @State private var profileViewModel = ProfileViewModel()
    @Environment(QuoteViewModel.self) private var quoteViewModel
    @Environment(LibraryViewModel.self) private var libraryViewModel
    
    private var privacyURL: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "HiloPrivacyPolicyURL") as? String,
              let url = URL(string: value), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // FONDO
                AppColors.background.ignoresSafeArea()
                ScrollView {
                    VStack (spacing: 16) {
                        
                        /// **Cabecera**
                        
                        VStack(alignment: .leading) {

                            ZStack(alignment: .bottom) {
                                
                                Group {
                                    if let image = profileViewModel.coverImage {
                                        ImageGradient(
                                            image: image,
                                            count: 3,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing,
                                            overlayOpacity: 0.18,
                                            saturation: 0.8
                                        )
                                    } else {
                                        AppColors.background
                                            .overlay {
                                                LinearGradient(
                                                    colors: [Color.primary.opacity(0.07), Color.primary.opacity(0.02)],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            }
                                    }
                                }
                                .frame(height: 180)
                                .frame(maxWidth: .infinity)
                                .overlay(alignment: .topTrailing) {
                                    Menu {
                                        NavigationLink(String(localized: "profile_edit")) {
                                            EditProfileView()
                                        }
                                        
                                        NavigationLink {
                                            ReadingRemindersView()
                                        } label: {
                                            Label("reminders_title", systemImage: "bell.badge")
                                        }

                                        NavigationLink {
                                            DeleteAccountView()
                                        } label: {
                                            Label("account_delete_title", systemImage: "person.crop.circle.badge.minus")
                                        }

                                        if let privacyURL {
                                            Link(destination: privacyURL) {
                                                Label("privacy_policy", systemImage: "hand.raised")
                                            }
                                        }

                                        Divider()
                                        
                                        Button(String(localized: "profile_sign_out"), role: .destructive) {
                                            Task {
                                                await authViewModel.signOut()
                                            }
                                        }
                                    } label: {
                                        Image(systemName: "gear")
                                            .font(.title2)
                                            .foregroundStyle(profileViewModel.coverImage == nil ? Color.primary : Color.white)
                                            .fontWeight(.regular)
                                            .padding(20)
                                            .padding(.top, 40)
                                    }
                                }

                                Group {
                                    if let image = profileViewModel.coverImage {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        ProfileAvatarPlaceholder(
                                            displayName: authViewModel.currentUser?.displayName ?? "",
                                            username: authViewModel.currentUser?.username ?? ""
                                        )
                                    }
                                }
                                .frame(width: 110, height: 110)
                                .clipShape(
                                    RoundedRectangle(
                                        cornerRadius: 20,
                                        style: .continuous
                                    )
                                )
                                .overlay {
                                    RoundedRectangle(
                                        cornerRadius: 20,
                                        style: .continuous
                                    )
                                    .stroke(
                                        AppColors.background,
                                        lineWidth: 4
                                    )
                                }
                                .offset(y: 40)
                            }


                            VStack(alignment: .center, spacing: 6) {

                                if let user = authViewModel.currentUser {
                                    Text(user.displayName)
                                        .font(.title2)
                                        .fontWeight(.bold)
                                        .foregroundStyle(AppColors.primaryStrong)

                                    Text(user.username)
                                        .font(.subheadline)
                                        .fontWeight(.bold)
                                        .foregroundStyle(AppColors.secondaryText)
                                } else if authViewModel.isLoadingProfile {
                                    ProgressView(String(localized: "common_loading"))
                                }

                                if authViewModel.profileLoadFailed {
                                    Text("profile_load_error")
                                        .font(.subheadline)
                                        .foregroundStyle(AppColors.secondaryText)
                                    Button("common_retry") {
                                        Task { await authViewModel.reloadCurrentUser() }
                                    }
                                }

                            }

                            .frame(maxWidth: .infinity)
                            .padding(.top, 42)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                    
                        /// **Estadisticas básica**
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            BasicStatisticCard(value: profileViewModel.readCount, title: String(localized: "books_read"))
                            BasicStatisticCard(value: profileViewModel.readingCount, title: String(localized: "reading"))
                            BasicStatisticCard(value: profileViewModel.toReadCount, title: String(localized: "to_read"))
                            BasicStatisticCard(value: profileViewModel.pagesRead, title: String(localized: "pages_read"))
                            BasicStatisticCard(value: profileViewModel.pagesRemaining, title: String(localized: "pages_remaining"))
                            BasicStatisticCard(value: profileViewModel.finishedThisYear, title: String(localized: "finished_this_year"))
                        }
                        
                        Spacer()
                        
                        /// **Leyendo actualmente**
                        
                        VStack(spacing: 5) {

                            Text(String(localized: "profile_currently_reading"))
                                .font(.headline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.bottom, 12)
                            if let id = authViewModel.currentUser?.id, !libraryViewModel.hasLoadedBooks(for: id) && !libraryViewModel.loadFailed {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                            } else if libraryViewModel.loadFailed && profileViewModel.currentlyReadingBooks.isEmpty {
                                Text("books_load_error_title").foregroundStyle(.secondary)
                            } else if profileViewModel.currentlyReadingBooks.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("profile_no_current_reading")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text("profile_no_current_reading_hint")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 8)
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(profileViewModel.currentlyReadingBooks, id: \.userBookId) { readingBook in

                                            if let book = libraryViewModel.userBooks.first(where: {
                                                $0.userBookId == readingBook.userBookId
                                            }) {
                                                NavigationLink {
                                                    LibraryBookDetailView(bookDetail: book)
                                                } label: {
                                                    ReadingCard(readingBook: readingBook)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        
                        /// **Citas del usuario**
                        
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(String(localized: "quotes_yours"))
                                    .font(.headline)
                                Spacer()
                                if !quoteViewModel.userQuotes.isEmpty {
                                    Button {
                                        AppHaptics.selection()
                                        showsQuotesGrid.toggle()
                                    } label: {
                                        Label(showsQuotesGrid ? String(localized: "collection_show_carousel") : String(localized: "quotes_show_grid"),
                                              systemImage: showsQuotesGrid ? "rectangle.portrait.on.rectangle.portrait" : "square.grid.2x2")
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 3)
                                    }
                                    .buttonStyle(.glass)
                                    .buttonBorderShape(.capsule)
                                    .controlSize(.regular)
                                    .tint(AppColors.accent)
                                }
                            }
                            .padding(.bottom, 4)

                            if quoteViewModel.userQuotes.isEmpty {
                                EmptyQuoteCard(style: .surface)
                                    .frame(maxWidth: .infinity)
                            } else if showsQuotesGrid {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12, alignment: .top)],
                                          alignment: .leading, spacing: 12) {
                                    ForEach(quoteViewModel.userQuotes, id: \.id) { quote in
                                        QuoteCardView(quote: quote, totalPages: quote.bookContext?.edition?.numberOfPages)
                                    }
                                }
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(alignment: .top, spacing: 12) {
                                        ForEach(Array(quoteViewModel.userQuotes.prefix(6)), id: \.id) { quote in
                                            QuoteCardView(
                                                quote: quote,
                                                totalPages: quote.bookContext?.edition?.numberOfPages
                                            )
                                            .containerRelativeFrame(.horizontal) { width, _ in max(0, width - 16) }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)                        
                    }
                    .padding(.bottom, 10)
                }
                .ignoresSafeArea(edges: .top)
            }
            .libraryData()
        }
        .task(id: "\(authViewModel.currentUser?.id.uuidString ?? "")-\(authViewModel.avatarRevision)") {
            guard let userID = authViewModel.currentUser?.id else { return }
            await profileViewModel.avatar.load(userID: userID, revision: authViewModel.avatarRevision)
        }
        .onChange(of: libraryViewModel.revision, initial: true) {
            profileViewModel.syncFromLibrary(libraryViewModel.userBooks)
        }
    }
}
