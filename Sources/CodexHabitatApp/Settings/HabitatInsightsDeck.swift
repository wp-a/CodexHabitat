import HabitatCore
import SwiftUI

struct HabitatInsightsDeck: View {
    let snapshot: CompanionProgressionSnapshot

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                sevenDayPulseCard
                multiAgentRadarCard
            }
            VStack(spacing: 12) {
                sevenDayPulseCard
                multiAgentRadarCard
            }
        }
    }

    private var sevenDayPulseCard: some View {
        let buckets = snapshot.dailyBuckets
        let maxValue = max(
            1,
            buckets.map { max($0.tokenCount > 0 ? $0.tokenCount / 1_000 : 0, $0.sessionCount * 50) }.max() ?? 1
        )
        let weekTokens = buckets.reduce(0) { $0 + $1.tokenCount }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(L10n.text("7-Day Coding Pulse"), systemImage: "chart.bar.xaxis")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                HabitatStatusPill(
                    text: weekTokens > 0
                        ? L10n.format("%@ Tokens", WidgetRailView.compactCount(weekTokens))
                        : L10n.format("%d sessions", snapshot.totalSessions),
                    tone: .accent
                )
            }

            if buckets.isEmpty {
                Spacer(minLength: 82)
            } else {
                HStack(alignment: .bottom, spacing: 9) {
                    ForEach(buckets) { bucket in
                        let metric = max(
                            bucket.tokenCount > 0 ? bucket.tokenCount / 1_000 : 0,
                            bucket.sessionCount * 50
                        )
                        let ratio = min(1.0, Double(metric) / Double(maxValue))
                        VStack(spacing: 5) {
                            Text(
                                bucket.tokenCount > 0
                                    ? WidgetRailView.compactCount(bucket.tokenCount)
                                    : (bucket.sessionCount > 0 ? "\(bucket.sessionCount)" : "·")
                            )
                            .font(.system(size: 9, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(bucket.isToday ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                    .fill(Color.primary.opacity(0.055))
                                    .frame(height: 70)
                                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                    .fill(
                                        bucket.isToday
                                            ? Color.accentColor
                                            : Color.accentColor.opacity(0.42)
                                    )
                                    .frame(height: max(bucket.sessionCount > 0 ? 9 : 3, 70 * ratio))
                            }

                            Text(bucket.shortWeekday)
                                .font(.system(size: 10, weight: bucket.isToday ? .semibold : .regular))
                                .foregroundStyle(bucket.isToday ? .primary : .secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 162, alignment: .topLeading)
        .background {
            HabitatCardSurface(cornerRadius: 12)
        }
    }

    private var multiAgentRadarCard: some View {
        let unlockedCount = snapshot.achievements.filter(\.isUnlocked).count

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label(L10n.text("Multi-Agent Radar"), systemImage: "dot.radiowaves.left.and.right")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                HabitatStatusPill(
                    text: L10n.format("%d/%d badges", unlockedCount, max(1, snapshot.achievements.count)),
                    tone: .neutral
                )
            }

            VStack(spacing: 7) {
                ForEach(snapshot.agents) { agent in
                    let isDetected = agent.status != .notDetected
                    let agentTint = Color(habitatHex: agent.tintHex)
                    HStack(spacing: 8) {
                        Circle()
                            .fill(isDetected ? agentTint : Color.secondary.opacity(0.30))
                            .frame(width: 6.5, height: 6.5)

                        Image(systemName: agent.symbol)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(isDetected ? agentTint : .secondary)
                            .frame(width: 15)

                        Text(agent.name)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(isDetected ? .primary : .secondary)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if agent.sessionCount > 0 {
                            Text(L10n.format("%d sessions", agent.sessionCount))
                                .font(.system(size: 10.5, design: .rounded).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        HabitatStatusPill(
                            text: L10n.text(agent.status.titleKey),
                            tone: statusTone(for: agent.status)
                        )
                    }
                }
            }

            if !snapshot.achievements.isEmpty {
                Divider()
                    .opacity(0.6)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 5),
                        GridItem(.flexible(), spacing: 5),
                        GridItem(.flexible(), spacing: 5),
                    ],
                    spacing: 5
                ) {
                    ForEach(snapshot.achievements) { badge in
                        HStack(spacing: 4) {
                            Image(systemName: badge.symbol)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(
                                    badge.isUnlocked ? Color.accentColor : Color.secondary.opacity(0.45)
                                )
                            Text(L10n.text(badge.titleKey))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(
                                    badge.isUnlocked ? Color.primary : Color.secondary.opacity(0.55)
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 4)
                        .background(
                            badge.isUnlocked
                                ? Color.accentColor.opacity(0.10)
                                : Color.primary.opacity(0.035),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                    }
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 162, alignment: .topLeading)
        .background {
            HabitatCardSurface(cornerRadius: 12)
        }
    }

    private func statusTone(for status: MultiAgentRadarEntry.Status) -> HabitatSemanticTone {
        switch status {
        case .activeNow: .positive
        case .activeToday: .accent
        case .idle, .notDetected: .neutral
        }
    }
}
