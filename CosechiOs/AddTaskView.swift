import SwiftUI
import CoreData

struct AddTaskView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    var crop: Crop? = nil
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var theme: AeroTheme
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var details: String = ""
    @State private var dueDate: Date = Date()
    @State private var reminder: Bool = true

    @State private var recurrence: String = "none"
    @State private var useRelative: Bool = false
    @State private var relativeDays: Int = 0
    @State private var showSaveError = false

    var body: some View {
        NavigationStack {
            FrutigerAeroBackground {
                ScrollView {
                    VStack(spacing: 16) {
                        // 📌 Sección Título y Detalles
                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(localization.localized("task_info_section"))
                                    .font(.headline)
                                    .foregroundColor(AeroPalette.textPrimary)
                                TextField(localization.localized("task_title"), text: $title)
                                    .aeroTextField()
                                    .accessibilityLabel(Text(localization.localized("task_title")))
                                TextField(localization.localized("task_details"), text: $details)
                                    .aeroTextField()
                                    .accessibilityLabel(Text(localization.localized("task_details")))
                            }
                        }

                        // 📌 Sección Fecha y Recordatorio
                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(localization.localized("task_schedule_section"))
                                    .font(.headline)
                                    .foregroundColor(AeroPalette.textPrimary)
                                DatePicker(localization.localized("task_due_date"),
                                           selection: $dueDate,
                                           displayedComponents: [.date, .hourAndMinute])
                                    .foregroundColor(AeroPalette.textPrimary)
                                    .accessibilityLabel(Text(localization.localized("task_due_date")))
                                Toggle(localization.localized("task_reminder"), isOn: $reminder)
                                    .foregroundColor(AeroPalette.textPrimary)
                                    .accessibilityLabel(Text(localization.localized("task_reminder")))
                                if reminder && !NotificationHelper.shouldSchedule(fireDate: NotificationHelper.reminderDate(dueDate: dueDate, relativeDays: useRelative ? relativeDays : 0), recurrence: recurrence) {
                                    Text(localization.localized("task_reminder_past_hint"))
                                        .font(.footnote)
                                        .foregroundColor(.orange)
                                }
                            }
                        }

                        // 📌 Sección Repetición
                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(localization.localized("task_repeat_section"))
                                    .font(.headline)
                                    .foregroundColor(AeroPalette.textPrimary)
                                Picker(localization.localized("task_repeat"), selection: $recurrence) {
                                    Text(localization.localized("repeat_none")).tag("none")
                                    Text(localization.localized("repeat_daily")).tag("daily")
                                    Text(localization.localized("repeat_weekly")).tag("weekly")
                                    Text(localization.localized("repeat_monthly")).tag("monthly")
                                }
                                .pickerStyle(.segmented)
                                .accessibilityLabel(Text(localization.localized("task_repeat")))

                                Toggle(localization.localized("task_remember_days_before"), isOn: $useRelative)
                                    .foregroundColor(AeroPalette.textPrimary)
                                    .accessibilityLabel(Text(localization.localized("task_remember_days_before")))

                                if useRelative {
                                    Stepper(value: $relativeDays, in: 0...30) {
                                        Text("\(localization.localized("task_days_before")) \(relativeDays)")
                                            .foregroundColor(AeroPalette.textPrimary)
                                    }
                                    .accessibilityLabel(Text(localization.localized("task_days_before")))
                                }
                            }
                        }

                        // 📌 Sección Cultivo Asociado
                        if let crop = crop {
                            GlassCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(localization.localized("task_associated_crop"))
                                        .font(.headline)
                                        .foregroundColor(AeroPalette.textPrimary)
                                    Text(localization.localized(crop.name ?? "crop_default"))
                                        .foregroundColor(.secondary)
                                        .accessibilityLabel(Text(localization.localized("task_associated_crop")))
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle(localization.localized("task_new"))
            .alert(localization.localized("task_save_error"), isPresented: $showSaveError) {
                Button(localization.localized("ok"), role: .cancel) {}
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(localization.localized("cancel")) { dismiss() }
                        .accessibilityLabel(Text(localization.localized("cancel")))
                        .accessibilityAddTraits(.isButton)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(localization.localized("save")) { saveTask() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel(Text(localization.localized("save")))
                        .accessibilityAddTraits(.isButton)
                }
            }
        }
    }

    private func saveTask() {
        let task = TaskEntity(context: viewContext)
        task.taskID = UUID()
        task.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        task.details = details.trimmingCharacters(in: .whitespacesAndNewlines)
        task.dueDate = dueDate
        task.reminder = reminder
        task.status = "pending"
        task.createdAt = Date()
        task.updatedAt = Date()
        if let c = crop { task.crop = c }

        task.recurrenceRule = recurrence
        task.relativeDays = Int16(useRelative ? relativeDays : 0)

        if let uid = appState.currentUserID {
            let ufr: NSFetchRequest<User> = User.fetchRequest()
            ufr.predicate = NSPredicate(format: "userID == %@", uid as CVarArg)
            ufr.fetchLimit = 1
            if let user = try? viewContext.fetch(ufr).first {
                task.user = user
            }
        }

        do {
            try viewContext.save()
            if reminder { NotificationHelper.scheduleNotification(for: task) }
            if let user = task.user {
                AchievementManager.award(action: .createTask, to: user.userID ?? UUID(), context: viewContext)
            }
            dismiss()
        } catch {
            viewContext.rollback()
            showSaveError = true
        }
    }
}
