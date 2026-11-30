// AchievementBadgeCard.swift
import SwiftUI

struct AchievementBadgeCard: View {
    let badgeID: String

    var body: some View {
        if let def = AchievementManager.badgeDefinitions[badgeID] {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.green.opacity(0.4), Color.blue.opacity(0.4)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 64, height: 64)
                        .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)

                    Image(systemName: def.symbol)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .foregroundColor(.white)
                        .shadow(radius: 2)
                }

                Text(LocalizationHelper.shared.localized(def.titleKey))
                    .font(.footnote).bold()
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(LocalizationHelper.shared.localized(def.descKey))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .padding()
            .aeroSurface(cornerRadius: 16)
        } else {
            EmptyView()
        }
    }
}
