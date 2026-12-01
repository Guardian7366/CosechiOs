// TaskListView.swift
import SwiftUI
import CoreData

/// Un grupo de la lista (encabezado + sus tareas).
private struct TaskGroup: Identifiable {
    let section: TaskSection
    let tasks: [TaskEntity]
    var id: Int { section.rawValue }
}

struct TaskListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var theme: AeroTheme
    
    @FetchRequest(
        entity: TaskEntity.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \TaskEntity.dueDate, ascending: true)],
        animation: .default
    )
    private var allTasks: FetchedResults<TaskEntity>

    @State private var filter: String = "pending" // "pending", "completed", "all"
    @State private var selectedTaskID: ManagedObjectIDWrapper? = nil
    @State private var showDeleteAlertFor: ManagedObjectIDWrapper? = nil

    private var today: Date { Calendar.current.startOfDay(for: Date()) }

    var body: some View {
        FrutigerAeroBackground {
            VStack {
                // 🔹 Filtro de tareas
                Picker("task_filter", selection: $filter) {
                    Text("task_pending").tag("pending")
                    Text("task_completed").tag("completed")
                    Text("task_all").tag("all")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(AeroPalette.fieldFill)
                )
                .padding(.top, 12)
                .accessibilityLabel(Text("task_filter"))
                .accessibilityHint(Text("task_filter_hint"))

                // 🔹 Lista de tareas
                List {
                    if filteredTasks.isEmpty {
                        VStack(spacing: 8) {
                            Image(AssetName.emptyTasks)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 200, maxHeight: 200)
                                .accessibilityHidden(true)
                            Text("tasks_list_empty")
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                    }

                    // Cada tarea cae en un solo grupo: atrasadas, hoy, próximas, sin fecha o completadas.
                    ForEach(sections) { group in
                        Section(header: Text(LocalizedStringKey(group.section.titleKey)).font(.headline).aeroTextPrimary(theme)) {
                            ForEach(group.tasks, id: \.objectID) { task in
                                taskRow(task)
                            }
                            .listRowBackground(Color.clear)
                        }
                        .accessibilityLabel(Text(LocalizedStringKey(group.section.titleKey)))
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
        // ✅ dejamos el título nativo (aunque sea negro)
        .navigationTitle("menu_all_tasks")
        // ✅ usamos toolbar para mostrar el título visible con estilo
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(LocalizationHelper.shared.localized("menu_all_tasks"))
                    .aeroTextPrimary(theme)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.35))
                    .cornerRadius(6)
                    .shadow(color: .black.opacity(0.7), radius: 3, x: 0, y: 1)
                    .font(.headline)
                    .accessibilityHidden(true)
            }
        }
        .sheet(item: $selectedTaskID) { wrapper in
            EditTaskView(taskID: wrapper.id)
                .environment(\.managedObjectContext, viewContext)
        }
        .alert(item: $showDeleteAlertFor) { wrapper in
            Alert(
                title: Text("task_delete_title"),
                message: Text("task_delete_message"),
                primaryButton: .destructive(Text("delete")) {
                    deleteTask(by: wrapper.id)
                },
                secondaryButton: .cancel(Text("cancel"))
            )
        }
    }

    // MARK: - Helpers

    /// Tareas del filtro actual agrupadas y en orden; los grupos vacíos no aparecen.
    private var sections: [TaskGroup] {
        let now = Date()
        let grouped = Dictionary(grouping: filteredTasks) {
            TaskSection.of(status: $0.status, dueDate: $0.dueDate, now: now)
        }
        return TaskSection.allCases.compactMap { section in
            guard let tasks = grouped[section], !tasks.isEmpty else { return nil }
            return TaskGroup(section: section, tasks: tasks)
        }
    }

    private var filteredTasks: [TaskEntity] {
        guard let uid = appState.currentUserID else { return [] }

        return allTasks.filter { task in
            task.user?.userID == uid
        }
        .filter { task in
            switch filter {
            case "pending": return task.status == "pending"
            case "completed": return task.status == "completed"
            default: return true
            }
        }
    }

    @ViewBuilder
    private func taskRow(_ task: TaskEntity) -> some View {
        GlassCard {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title ?? LocalizationHelper.shared.localized("task_no_title"))
                        .font(.headline)
                        .aeroTextPrimary(theme)
                        .strikethrough(task.status == "completed")

                    if let due = task.dueDate {
                        Text("\(LocalizationHelper.shared.localized("task_due_prefix")) \(due.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .aeroTextSecondary(theme)
                    }

                    if let crop = task.crop {
                        Text("\(LocalizationHelper.shared.localized("task_crop_prefix")) \(LocalizationHelper.shared.localized(crop.name ?? "-"))")
                            .font(.caption2)
                            .aeroTextSecondary(theme)
                    }
                }
                Spacer()

                if task.status == "pending" {
                    Button {
                        completeTask(task)
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .aeroIcon(size: 22)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("task_mark_complete"))
                    .accessibilityHint(Text("task_toggle_hint"))
                } else {
                    Image(systemName: "checkmark.circle")
                        .foregroundColor(.gray)
                        .aeroIcon(size: 22)
                        .accessibilityLabel(Text("task_status_completed"))
                }

                Button {
                    selectedTaskID = ManagedObjectIDWrapper(id: task.objectID)
                } label: {
                    Image(systemName: "pencil")
                        .aeroIcon(size: 20)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("task_edit"))

                Button(role: .destructive) {
                    showDeleteAlertFor = ManagedObjectIDWrapper(id: task.objectID)
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                        .aeroIcon(size: 20)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("task_delete_label"))
                .accessibilityHint(Text("task_delete_hint"))
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(task.title ?? LocalizationHelper.shared.localized("task_no_title")))
        .accessibilityValue(Text(LocalizedStringKey(task.status == "completed" ? "task_status_completed" : "task_status_pending")))
    }

    private func completeTask(_ task: TaskEntity) {
        do {
            try TaskHelper.complete(task, in: viewContext)
        } catch {
            print("❌ Error guardando completion: \(error)")
        }
    }

    private func deleteTask(by objectID: NSManagedObjectID) {
        viewContext.perform {
            do {
                if let t = try viewContext.existingObject(with: objectID) as? TaskEntity {
                    NotificationHelper.cancelNotification(for: t)
                    viewContext.delete(t)
                    try viewContext.save()
                    print("🗑️ Tarea eliminada: \(t.title ?? "—")")
                }
            } catch {
                print("❌ Error al eliminar tarea: \(error)")
                viewContext.rollback()
            }
            debugPrintCounts()
        }
    }

    private func debugPrintCounts() {
        let tfr: NSFetchRequest<TaskEntity> = TaskEntity.fetchRequest()
        let ufr: NSFetchRequest<User> = User.fetchRequest()
        let cfr: NSFetchRequest<Crop> = Crop.fetchRequest()
        let ucfr: NSFetchRequest<UserCollection> = UserCollection.fetchRequest()
        let tcount = (try? viewContext.count(for: tfr)) ?? -1
        let ucount = (try? viewContext.count(for: ufr)) ?? -1
        let ccount = (try? viewContext.count(for: cfr)) ?? -1
        let uccount = (try? viewContext.count(for: ucfr)) ?? -1
        print("DEBUG counts -> Tasks:\(tcount) Users:\(ucount) Crops:\(ccount) UserCollections:\(uccount)")
    }
}
