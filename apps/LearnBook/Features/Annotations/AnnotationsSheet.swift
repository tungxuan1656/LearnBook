import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

struct AnnotationsSheet: View {
    @Bindable var model: BookAnnotationsModel
    let bookTitle: String
    let format: BookFormat
    let unitTitleProvider: (Int) -> String
    let onJump: (BookAnnotation) -> Void
    let onAskAI: (BookAnnotation) -> Void
    let onSaveNote: () -> Void
    let onDelete: (BookAnnotation) -> Void
    let onCopiedMarkdown: () -> Void
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if let error = model.loadError, model.annotations.isEmpty {
                    ContentUnavailableView(
                        String(localized: "annotations.error.title", defaultValue: "Unable to Load Annotations",
                               bundle: L10n.bundle, locale: L10n.locale),
                        systemImage: "exclamationmark.triangle",
                        description: Text(error)
                    )
                } else if model.annotations.isEmpty {
                    ContentUnavailableView(
                        String(localized: "annotations.empty.title", defaultValue: "No highlights yet",
                               bundle: L10n.bundle, locale: L10n.locale),
                        systemImage: "highlighter",
                        description: Text(
                            String(
                                localized: "annotations.empty.subtitle",
                                defaultValue: "Select text in the book and choose Highlight or Note.",
                                bundle: L10n.bundle, locale: L10n.locale
                            )
                        )
                    )
                } else {
                    List {
                        if let error = model.loadError {
                            Section {
                                Text(error)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                        ForEach(model.annotations) { item in
                            annotationRow(item)
                        }
                    }
                }
            }
            .navigationTitle(String(localized: "annotations.title", defaultValue: "Notes & Highlights",
                                    bundle: L10n.bundle, locale: L10n.locale))
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(String(localized: "common.close", defaultValue: "Close",
                                      bundle: L10n.bundle, locale: L10n.locale), action: onClose)
                            .accessibilityIdentifier("annotationsCloseButton")
                    }
                    if !model.annotations.isEmpty {
                        ToolbarItem(placement: .automatic) {
                            exportMenu
                        }
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 460)
        #endif
        .sheet(
            isPresented: Binding(
                get: { model.isNoteEditorPresented },
                set: {
                    if !$0 {
                        model.dismissNoteEditor()
                    }
                }
            )
        ) {
            AnnotationNoteEditorSheet(
                model: model,
                onSave: onSaveNote,
                onDelete: onDelete,
                onAskAI: onAskAI,
                onCancel: { model.dismissNoteEditor() }
            )
        }
    }

    private var markdownText: String {
        model.markdownExport(
            bookTitle: bookTitle,
            format: format,
            unitTitleProvider: unitTitleProvider
        )
    }

    private var exportMenu: some View {
        Menu {
            ShareLink(
                item: markdownText,
                subject: Text(bookTitle),
                message: Text(String(localized: "annotations.export.subject", defaultValue: "Book Notes",
                                     bundle: L10n.bundle, locale: L10n.locale))
            ) {
                Label(
                    String(localized: "annotations.export.share", defaultValue: "Share Markdown",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "square.and.arrow.up"
                )
            }
            Button {
                copyToClipboard(markdownText)
                onCopiedMarkdown()
            } label: {
                Label(
                    String(localized: "annotations.export.copy", defaultValue: "Copy Markdown",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "doc.on.doc"
                )
            }
        } label: {
            Label(
                String(localized: "annotations.export.button", defaultValue: "Export Markdown",
                       bundle: L10n.bundle, locale: L10n.locale),
                systemImage: "square.and.arrow.up"
            )
            .labelStyle(.iconOnly)
        }
        .accessibilityIdentifier("annotationsExportButton")
    }

    private func annotationRow(_ item: BookAnnotation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                onJump(item)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(unitLabel(for: item))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.yellow.opacity(0.85))
                            .frame(width: 3)
                        Text(item.quote)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(4)
                            .multilineTextAlignment(.leading)
                    }
                    if let note = item.trimmedNote {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            annotationRowActions(item)
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("annotationRow.\(item.id.uuidString)")
    }

    private func annotationRowActions(_ item: BookAnnotation) -> some View {
        HStack(spacing: 14) {
            Button {
                model.beginEdit(item)
            } label: {
                Label(
                    item.trimmedNote == nil
                        ? String(localized: "annotations.action.addNote", defaultValue: "Add Note",
                                 bundle: L10n.bundle, locale: L10n.locale)
                        : String(localized: "annotations.action.editNote", defaultValue: "Edit Note",
                                 bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "pencil"
                )
                .font(.caption2.weight(.medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignTokens.accent)

            Button {
                onAskAI(item)
            } label: {
                Label(
                    String(localized: "ai.askSelection.button", defaultValue: "Ask AI",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "sparkles"
                )
                .font(.caption2.weight(.medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignTokens.accent)

            Spacer()

            Button(role: .destructive) {
                onDelete(item)
            } label: {
                Image(systemName: "trash")
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "common.delete", defaultValue: "Delete",
                                       bundle: L10n.bundle, locale: L10n.locale))
        }
    }

    private func unitLabel(for item: BookAnnotation) -> String {
        let title = unitTitleProvider(item.unitIndex).trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty {
            return title
        }
        return format == .pdf
            ? String(localized: "ai.sources.page", defaultValue: "Page \(item.unitIndex + 1)",
                     bundle: L10n.bundle, locale: L10n.locale)
            : String(localized: "ai.sources.chapter", defaultValue: "Chapter \(item.unitIndex + 1)",
                     bundle: L10n.bundle, locale: L10n.locale)
    }

    private func copyToClipboard(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

struct AnnotationNoteEditorSheet: View {
    @Bindable var model: BookAnnotationsModel
    let onSave: () -> Void
    let onDelete: ((BookAnnotation) -> Void)?
    let onAskAI: ((BookAnnotation) -> Void)?
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section(String(
                    localized: "annotations.editor.quote", defaultValue: "Excerpt",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    Text(model.activeEditorQuote)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(6)
                }

                Section(String(
                    localized: "annotations.editor.note", defaultValue: "Note",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    TextEditor(text: $model.draftNote)
                        .frame(minHeight: 110)
                        .accessibilityIdentifier("annotationNoteTextEditor")
                }

                if let error = model.editorError {
                    Section {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                if let existing = model.editingAnnotation {
                    Section {
                        if let onAskAI {
                            Button {
                                onAskAI(existing)
                            } label: {
                                Label(
                                    String(localized: "ai.askSelection.button", defaultValue: "Ask AI",
                                           bundle: L10n.bundle, locale: L10n.locale),
                                    systemImage: "sparkles"
                                )
                            }
                        }
                        if let onDelete {
                            Button(role: .destructive) {
                                onDelete(existing)
                            } label: {
                                Label(
                                    String(
                                        localized: "annotations.action.deleteHighlight",
                                        defaultValue: "Delete Highlight",
                                        bundle: L10n.bundle, locale: L10n.locale
                                    ),
                                    systemImage: "trash"
                                )
                            }
                        }
                    }
                }
            }
            .navigationTitle(
                model.editingAnnotation == nil
                    ? String(localized: "annotations.editor.newTitle", defaultValue: "Add Note",
                             bundle: L10n.bundle, locale: L10n.locale)
                    : String(localized: "annotations.editor.editTitle", defaultValue: "Edit Note",
                             bundle: L10n.bundle, locale: L10n.locale)
            )
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "common.cancel", defaultValue: "Cancel",
                                  bundle: L10n.bundle, locale: L10n.locale), action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "common.save", defaultValue: "Save",
                                  bundle: L10n.bundle, locale: L10n.locale), action: onSave)
                        .accessibilityIdentifier("annotationNoteSaveButton")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 340)
        #endif
    }
}
