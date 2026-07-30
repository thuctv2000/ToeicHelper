import SwiftUI
import SwiftData

/// Cho phép user tự đặt bảng khoảng thời gian ôn (thay lịch SRS mặc định) riêng cho một bộ.
struct StudySetIntervalSettingsView: View {
    @Bindable var studySet: StudySet
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.deps) private var deps

    enum Unit: String, CaseIterable {
        case minutes = "Phút"
        case hours = "Giờ"
        case days = "Ngày"

        var seconds: TimeInterval {
            switch self {
            case .minutes: return 60
            case .hours: return 3600
            case .days: return 86400
            }
        }
    }

    @State private var rows: [(value: Int, unit: Unit)] = []

    var body: some View {
        Form {
            Section {
                ForEach(rows.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(FlashCard.levelLabel(forLevel: index))
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Stepper(value: Binding(
                                get: { rows[index].value },
                                set: { rows[index].value = max(1, $0) }
                            ), in: 1...999) {
                                Text("\(rows[index].value)")
                                    .frame(width: 32, alignment: .trailing)
                            }
                            .fixedSize()
                        }
                        Picker("", selection: Binding(
                            get: { rows[index].unit },
                            set: { rows[index].unit = $0 }
                        )) {
                            ForEach(Unit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Khoảng thời gian ôn theo mức")
            } footer: {
                Text("Mức càng cao (nhớ tốt) thì khoảng ôn càng dài. Áp dụng riêng cho bộ \"\(studySet.name)\".")
            }

            Section {
                Button("Khôi phục mặc định", role: .destructive) {
                    rows = Self.rows(from: FlashCard.intervals)
                }
            }
        }
        .navigationTitle("Cài đặt ôn tập")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .frame(minWidth: 420, minHeight: 480)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Hủy") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Lưu") { save() }.bold()
            }
        }
        .onAppear {
            rows = Self.rows(from: studySet.reviewIntervals.isEmpty ? FlashCard.intervals : studySet.reviewIntervals)
        }
    }

    private func save() {
        studySet.reviewIntervals = rows.map { TimeInterval($0.value) * $0.unit.seconds }
        deps.makeFlashCardRepository(modelContext).save()
        dismiss()
    }

    /// Quy đổi mảng giây thành cặp (giá trị, đơn vị) dễ đọc nhất cho từng mức.
    private static func rows(from intervals: [TimeInterval]) -> [(value: Int, unit: Unit)] {
        intervals.map { secs in
            if secs.truncatingRemainder(dividingBy: Unit.days.seconds) == 0 && secs >= Unit.days.seconds {
                return (Int(secs / Unit.days.seconds), .days)
            } else if secs.truncatingRemainder(dividingBy: Unit.hours.seconds) == 0 && secs >= Unit.hours.seconds {
                return (Int(secs / Unit.hours.seconds), .hours)
            } else {
                return (max(1, Int(secs / Unit.minutes.seconds)), .minutes)
            }
        }
    }
}
