import SwiftUI

struct QuoteTemplateEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(QuoteViewModel.self) private var quotes
    @Environment(\.dynamicTypeSize) private var typeSize
    let quote: Quote
    @Binding var templates: [ShareTemplateDefinition]
    @State private var selectionID: Int?
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var saveFailed = false

    private var selected: ShareTemplateDefinition? {
        ShareTemplateDefinition.resolve(selectionID ?? quote.templateId, in: templates)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let selected {
                    VStack(alignment: .leading, spacing: 20) {
                        QuotePaper(quote: quote, template: selected, showsSource: true) { EmptyView() }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 140 : 94),
                                                     spacing: 12, alignment: .top)], spacing: 16) {
                            ForEach(templates) { template in
                                option(template, selected: template.id == selected.id)
                            }
                        }
                        .disabled(isSaving)
                    }
                    .padding(20)
                } else if isLoading {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 180)
                } else {
                    VStack(spacing: 16) {
                        Text("quote_templates_unavailable")
                        Button("common_retry") { Task { await load() } }
                            .buttonStyle(.bordered)
                    }
                    .multilineTextAlignment(.center)
                    .padding(32)
                }
            }
            .background(AppColors.background)
            .navigationTitle("quote_template_title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common_cancel") { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        guard let selected, !isSaving else { return }
                        isSaving = true
                        Task { await save(selected) }
                    } label: {
                        if isSaving { ProgressView() } else { Text("common_save") }
                    }
                    .disabled(isSaving || selected == nil)
                    .accessibilityIdentifier("quote.template.save")
                }
            }
            .alert("quote_template_save_failed", isPresented: $saveFailed) {
                Button("common_close", role: .cancel) {}
            } message: {
                Text("quote_template_save_retry")
            }
            .task {
                if templates.isEmpty { await load() }
            }
        }
        .tint(AppColors.accent)
        .interactiveDismissDisabled(isSaving)
    }

    private func option(_ template: ShareTemplateDefinition, selected: Bool) -> some View {
        Button {
            AppHaptics.selection()
            selectionID = template.id
        } label: {
            VStack(spacing: 7) {
                QuoteTemplateBackground(template: template, coverURL: quote.coverURL)
                    .frame(height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(template.foregroundColor)
                        }
                    }
                    .padding(4)
                    .overlay {
                        if selected {
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(AppColors.accent, lineWidth: 2)
                        }
                    }
                Text(template.title)
                    .font(.caption.weight(selected ? .semibold : .regular))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(template.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("quote.template.\(template.id)")
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        if let loaded = try? await ShareTemplateService.shared.getTemplates(), !Task.isCancelled {
            templates = loaded
        }
    }

    private func save(_ template: ShareTemplateDefinition) async {
        defer { isSaving = false }
        do {
            try await quotes.updateQuoteTemplate(quoteId: quote.id, templateId: template.id)
            AppHaptics.success()
            dismiss()
        } catch {
            AppHaptics.error()
            saveFailed = true
        }
    }
}
