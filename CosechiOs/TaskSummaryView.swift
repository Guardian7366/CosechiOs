// TaskSummaryView.swift
import SwiftUI
import CoreData

struct TaskSummaryView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var theme: AeroTheme

    @FetchRequest(
        entity: TaskEntity.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \TaskEntity.dueDate, ascending: true)],
        animation: .default
    )
    private var allTasks: FetchedResults<TaskEntity>

    private var filteredTasks: [TaskEntity] {
        guard let uid = appState.currentUserID else { return [] }
        return allTasks.filter { $0.user?.userID == uid }
    }

    private var pendingTasks: Int {
        filteredTasks.filter { $0.status == "pending" }.count
    }

    private var completedTasks: Int {
        filteredTasks.filter { $0.status == "completed" }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("task_summary_title")
                .font(.headline)
                .foregroundColor(AeroPalette.textPrimary)
                .accessibilityLabel(localization.localized("task_summary_title"))

            HStack {
                Text("\(localization.localized("task_pending")): \(pendingTasks)")
                    .foregroundStyle(AeroPalette.textAccent)
                    .accessibilityLabel("\(localization.localized("task_pending")): \(pendingTasks)")
                Spacer()
                Text("\(localization.localized("task_completed")): \(completedTasks)")
                    .foregroundStyle(AeroPalette.textSuccess)
                    .accessibilityLabel("\(localization.localized("task_completed")): \(completedTasks)")
            }
            .font(.subheadline).bold()
        }
        .padding()
        .aeroSurface()
        .accessibilityElement(children: .combine)
        .accessibilityHint(localization.localized("task_summary_hint"))
    }
}
