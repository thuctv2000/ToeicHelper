import SwiftUI
import Charts

/// Màn thống kê luyện nghe: chuỗi ngày liên tiếp (streak), tổng số câu đã chép, số bài hoàn thành,
/// và biểu đồ cột 7 ngày gần nhất. Dữ liệu lấy từ ProgressStore (local-first); nếu GET /me/stats
/// thành công thì ưu tiên hiển thị số liệu server (đầy đủ hơn, tính cả các thiết bị khác).
struct ListeningStatsView: View {
    @ObservedObject private var progressStore = ProgressStore.shared
    @State private var remoteStats: ListeningStats?
    @State private var isLoading = false

    private let api = ListeningAPIClient.shared

    private var streakCurrent: Int { remoteStats?.streakCurrent ?? progressStore.currentStreak }
    private var streakBest: Int { remoteStats?.streakBest ?? progressStore.bestStreak }
    private var totalSentences: Int { remoteStats?.totalSentences ?? progressStore.totalSentencesAllTime }
    private var lessonsCompleted: Int { remoteStats?.lessonsCompleted ?? progressStore.lessonsCompletedCount }
    private var totalMinutes: Int { (remoteStats?.totalSeconds ?? progressStore.totalSecondsAllTime) / 60 }

    private var last7Days: [(date: String, sentences: Int)] {
        if let remoteStats {
            return remoteStats.last7Days.map { (date: $0.date, sentences: $0.sentences) }
        }
        return progressStore.last7DaysSentenceCounts()
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                streakCard
                statsGrid
                chartCard
            }
            .padding()
        }
        .navigationTitle("Thống kê luyện nghe")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task { await loadRemoteStats() }
        .refreshable { await loadRemoteStats() }
    }

    private var streakCard: some View {
        HStack(spacing: 20) {
            VStack(spacing: 4) {
                Text("🔥")
                    .font(.system(size: 40))
                Text("\(streakCurrent)")
                    .font(.title.bold())
                Text("ngày liên tiếp")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "trophy.fill").foregroundStyle(.yellow)
                    Text("Kỷ lục: \(streakBest) ngày")
                        .font(.subheadline.weight(.medium))
                }
                if isLoading {
                    HStack(spacing: 4) {
                        ProgressView().controlSize(.mini)
                        Text("Đang đồng bộ...")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else if remoteStats != nil {
                    Label("Đã đồng bộ máy chủ", systemImage: "checkmark.icloud")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Label("Dữ liệu cục bộ", systemImage: "iphone")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding()
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private var statsGrid: some View {
        HStack(spacing: 12) {
            statTile(value: "\(totalSentences)", label: "Câu đã chép", icon: "text.alignleft", color: .blue)
            statTile(value: "\(lessonsCompleted)", label: "Bài hoàn thành", icon: "checkmark.seal.fill", color: .green)
            statTile(value: "\(totalMinutes)", label: "Phút đã học", icon: "clock.fill", color: .orange)
        }
    }

    private func statTile(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(value)
                .font(.title2.bold())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("7 ngày gần nhất")
                .font(.headline)

            Chart(last7Days, id: \.date) { day in
                BarMark(
                    x: .value("Ngày", shortDay(day.date)),
                    y: .value("Số câu", day.sentences)
                )
                .foregroundStyle(Color.accentColor)
                .cornerRadius(4)
            }
            .frame(height: 180)
        }
        .padding()
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private func shortDay(_ dateKey: String) -> String {
        guard let date = ProgressStore.date(fromKey: dateKey) else { return dateKey }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "E"
        return formatter.string(from: date)
    }

    private func loadRemoteStats() async {
        isLoading = true
        defer { isLoading = false }
        do {
            remoteStats = try await api.fetchStats()
        } catch {
            // Backend chưa sẵn sàng (503) hoặc mất mạng: giữ số liệu cục bộ.
        }
    }
}

#Preview {
    NavigationStack {
        ListeningStatsView()
    }
}
