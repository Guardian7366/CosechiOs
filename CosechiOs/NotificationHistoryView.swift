// NotificationHistoryView.swift
import SwiftUI
import CoreData

struct NotificationHistoryView: View {
    @Environment(\.locale) private var appLocale
    private var localization: LocalizationHelper { LocalizationHelper(language: appLocale.identifier) }
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var theme: AeroTheme
    @EnvironmentObject var appState: AppState

    @FetchRequest(
        entity: NotificationLog.entity(),
        sortDescriptors: [NSSortDescriptor(key: "date", ascending: false)]
    )
    private var allLogs: FetchedResults<NotificationLog>

    /// Solo las notificaciones de la cuenta con sesión abierta.
    private var logs: [NotificationLog] {
        guard let uid = appState.currentUserID else { return [] }
        return allLogs.filter { $0.user?.userID == uid }
    }

    private func typeTitle(_ type: String) -> String {
        let key = "history_type_\(type)"
        let text = localization.localized(key)
        return text == key ? type.capitalized : text
    }

    var body: some View {
        FrutigerAeroBackground {
            List {
                if logs.isEmpty {
                    VStack(spacing: 8) {
                        Image(AssetName.emptyNotifications)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 200, maxHeight: 200)
                            .accessibilityHidden(true)
                        Text("history_no_notifications")
                            .foregroundColor(.secondary)
                            .accessibilityLabel(Text("history_no_notifications"))
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(logs, id: \.id) { log in
                        GlassCard {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(log.title ?? "")
                                        .font(.headline)
                                        .foregroundColor(AeroPalette.textPrimary)
                                    Spacer()
                                    if let d = log.date {
                                        Text(d, style: .time)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                            .accessibilityLabel(Text("history_time_label"))
                                            .accessibilityValue(Text(d.appFormatted(date: .abbreviated, time: .shortened)))
                                    }
                                }
                                Text(log.body ?? "")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)

                                if let t = log.type {
                                    Text(typeTitle(t))
                                        .font(.caption2)
                                        .foregroundColor(theme.accent)
                                }
                            }
                        }
                        .listRowBackground(Color.clear)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(log.title ?? ""))
                        .accessibilityValue(Text(log.body ?? ""))
                        .accessibilityHint(Text(typeTitle(log.type ?? "—")))
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .navigationTitle("history_title")
        }
    }
}
