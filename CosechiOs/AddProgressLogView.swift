import SwiftUI
import CoreData
import UIKit

struct AddProgressLogView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var theme: AeroTheme
    @Environment(\.dismiss) private var dismiss

    let crop: Crop

    @State private var note: String = ""
    @State private var image: UIImage?
    @State private var showImagePicker = false
    @State private var category: String = ProgressCategory.defaultKey

    let categories = ProgressCategory.keys

    var body: some View {
        NavigationStack {
            FrutigerAeroBackground {
                ScrollView {
                    VStack(spacing: 16) {
                        // 📝 Nota
                        GlassCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("progress_note")
                                    .font(.headline)
                                    .foregroundColor(AeroPalette.textPrimary.opacity(0.9))

                                ZStack(alignment: .topLeading) {
                                    if note.isEmpty {
                                        Text("progress_note_placeholder")
                                            .foregroundColor(AeroPalette.textPrimary.opacity(0.4))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 14)
                                            .accessibilityHidden(true)
                                    }
                                    TextEditor(text: $note)
                                        .scrollContentBackground(.hidden)
                                        .frame(minHeight: 120)
                                        .padding(8)
                                        .background(AeroPalette.fieldFill)
                                        .cornerRadius(10)
                                        .foregroundColor(AeroPalette.textPrimary)
                                        .accessibilityLabel("progress_note")
                                        .accessibilityHint("a11y_log_note_add")
                                }
                            }
                        }

                        // 📂 Categoría
                        GlassCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("progress_category")
                                    .font(.headline)
                                    .foregroundColor(AeroPalette.textPrimary.opacity(0.9))

                                Picker("progress_category", selection: $category) {
                                    ForEach(categories, id: \.self) { cat in
                                        Text(LocalizedStringKey(cat)).tag(cat)
                                    }
                                }
                                .pickerStyle(.menu)
                                .foregroundColor(AeroPalette.textPrimary)
                                .accessibilityLabel("progress_category")
                                .accessibilityHint("a11y_log_category_add")
                            }
                        }

                        // 📸 Foto
                        GlassCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("progress_photo")
                                    .font(.headline)
                                    .foregroundColor(AeroPalette.textPrimary.opacity(0.9))

                                if let img = image {
                                    VStack {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(height: 200)
                                            .accessibilityLabel(Text("progress_photo_selected"))

                                        Button("remove_photo") { image = nil }
                                            .foregroundColor(.red)
                                            .accessibilityLabel("remove_photo")
                                            .accessibilityHint("a11y_log_photo_remove")
                                    }
                                } else {
                                    Button("add_photo") { showImagePicker = true }
                                        .buttonStyle(AeroButtonStyle(filled: false))
                                        .accessibilityLabel("add_photo")
                                        .accessibilityHint("a11y_log_photo_add")
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("new_progress")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel") { dismiss() }
                        .accessibilityLabel("cancel")
                        .accessibilityHint(Text("cancel_hint"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("save") {
                        saveLog()
                        dismiss()
                    }
                    .disabled(note.isEmpty && image == nil)
                    .accessibilityLabel("save")
                    .accessibilityHint("a11y_log_save_add")
                }
            }
            .sheet(isPresented: $showImagePicker) {
                ImagePicker(image: $image, sourceType: .photoLibrary)
                    .accessibilityLabel("image_picker")
                    .accessibilityHint("a11y_log_picker_add")
            }
        }
    }

    private func saveLog() {
        guard let userID = appState.currentUserID else { return }
        let fr: NSFetchRequest<User> = User.fetchRequest()
        fr.predicate = NSPredicate(format: "userID == %@", userID as CVarArg)
        if let user = try? viewContext.fetch(fr).first {
            ProgressLogHelper.addLog(
                for: crop,
                user: user,
                note: note.isEmpty ? nil : note,
                image: image,
                category: category,
                context: viewContext
            )
            AchievementManager.award(action: .addProgressLog, to: user.userID ?? UUID(), context: viewContext)
        }
    }
}
