import SwiftUI
import CoreData
import UserNotifications

struct EditTaskView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var theme: AeroTheme

    let taskID: NSManagedObjectID

    @State private var initialTitle = ""
    @State private var initialDetails = ""
    @State private var title: String = ""
    @State private var details: String = ""
    @State private var dueDate: Date = Date()
    @State private var reminder: Bool = true

    @State private var recurrence: String = "none"
    @State private var useRelative: Bool = false
    @State private var relativeDays: Int = 0

    @State private var liveTask: TaskEntity?
    @State private var showMissingAlert = false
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
                        if let crop = liveTask?.crop {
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
            .navigationTitle(localization.localized("edit_task"))
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(localization.localized("cancel")) { dismiss() }
                        .accessibilityLabel(Text(localization.localized("cancel")))
                        .accessibilityAddTraits(.isButton)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(localization.localized("save")) {
                        // Si el guardado falla se queda en la pantalla y avisa (antes se cerraba sin decir nada).
                        if saveChanges() { dismiss() } else { showSaveError = true }
                    }
                    // Igual que al crear: sin título no se puede guardar.
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel(Text(localization.localized("save")))
                    .accessibilityAddTraits(.isButton)
                }
            }
            .onAppear(perform: loadLiveTask)
            .alert(localization.localized("task_save_error"), isPresented: $showSaveError) {
                Button(localization.localized("ok"), role: .cancel) {}
            }
            .alert(localization.localized("task_not_found"), isPresented: $showMissingAlert) {
                Button(localization.localized("ok"), role: .cancel) { dismiss() }
            } message: {
                Text(localization.localized("task_not_found_message"))
            }
        }
    }

    private func loadLiveTask() {
        do {
            let obj = try viewContext.existingObject(with: taskID)
            guard let t = obj as? TaskEntity else {
                showMissingAlert = true
                return
            }
            self.liveTask = t
            let displayed = SowingCalendarHelper.localizedText(for: t, using: localization)
            initialTitle = displayed.title ?? ""
            initialDetails = displayed.details ?? ""
            title = initialTitle
            details = initialDetails
            self.dueDate = t.dueDate ?? Date()
            self.reminder = t.reminder
            self.recurrence = t.recurrenceRule ?? "none"
            let rd = Int(t.relativeDays)
            self.relativeDays = rd
            self.useRelative = rd > 0
        } catch {
            showMissingAlert = true
        }
    }

    /// Devuelve `true` si los cambios quedaron guardados.
    private func saveChanges() -> Bool {
        guard let t = liveTask else { return false }
        var saved = false
        viewContext.performAndWait {
            if title != initialTitle {
                t.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if details != initialDetails {
                t.details = details.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            t.dueDate = dueDate
            t.reminder = reminder
            t.updatedAt = Date()

            t.recurrenceRule = recurrence
            t.relativeDays = Int16(useRelative ? Int16(relativeDays) : 0)

            // Primero guardar; los avisos se programan con lo que quedó guardado.
            do {
                try viewContext.save()
                saved = true
                if reminder {
                    NotificationHelper.reschedule(for: t)
                } else {
                    NotificationHelper.cancelNotification(for: t)
                }
            } catch {
                viewContext.rollback()
            }
        }
        return saved
    }
}
