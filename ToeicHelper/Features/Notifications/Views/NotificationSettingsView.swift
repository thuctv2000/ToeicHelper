import SwiftUI
import UserNotifications

/// Màn hình cài đặt thông báo: xin quyền hệ thống, bật/tắt nhắc học hằng ngày,
/// và bật/tắt từng loại thông báo (nhắc nhở, nội dung mới, chung).
struct NotificationSettingsView: View {
    @ObservedObject private var notificationService = NotificationService.shared

    @State private var showingPrePrompt = false
    @State private var dailyReminderEnabled = NotificationService.shared.dailyReminderEnabled
    @State private var reminderTime: Date = Self.makeTime(
        hour: NotificationService.shared.dailyReminderHour,
        minute: NotificationService.shared.dailyReminderMinute
    )
    @State private var notifyReminders = NotificationService.shared.notifyReminders
    @State private var notifyContent = NotificationService.shared.notifyContent
    @State private var notifyGeneral = NotificationService.shared.notifyGeneral

    var body: some View {
        Form {
            Section("Quyền thông báo") {
                HStack {
                    Text("Trạng thái")
                    Spacer()
                    Text(statusText)
                        .foregroundStyle(.secondary)
                }

                if notificationService.authorizationStatus == .denied {
                    Button("Mở Cài đặt") {
                        notificationService.openSystemSettings()
                    }
                } else if notificationService.authorizationStatus != .authorized {
                    Button("Bật thông báo") {
                        showingPrePrompt = true
                    }
                }
            }

            Section("Nhắc học hằng ngày") {
                Toggle("Nhắc học mỗi ngày", isOn: $dailyReminderEnabled)
                    .onChange(of: dailyReminderEnabled) { _, enabled in
                        if enabled {
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
                            notificationService.scheduleDailyReminder(
                                hour: comps.hour ?? 19,
                                minute: comps.minute ?? 0
                            )
                        } else {
                            notificationService.cancelDailyReminder()
                        }
                    }

                if dailyReminderEnabled {
                    DatePicker("Giờ nhắc", selection: $reminderTime, displayedComponents: .hourAndMinute)
                        .onChange(of: reminderTime) { _, newValue in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                            notificationService.scheduleDailyReminder(
                                hour: comps.hour ?? 19,
                                minute: comps.minute ?? 0
                            )
                        }
                }
            }

            Section("Loại thông báo") {
                Toggle("Nhắc nhở", isOn: $notifyReminders)
                    .onChange(of: notifyReminders) { _, newValue in
                        notificationService.notifyReminders = newValue
                    }
                Toggle("Nội dung mới", isOn: $notifyContent)
                    .onChange(of: notifyContent) { _, newValue in
                        notificationService.notifyContent = newValue
                    }
                Toggle("Chung", isOn: $notifyGeneral)
                    .onChange(of: notifyGeneral) { _, newValue in
                        notificationService.notifyGeneral = newValue
                    }
            }
        }
        .navigationTitle("Cài đặt thông báo")
        .onAppear {
            notificationService.refreshAuthorizationStatus()
        }
        .alert("Bật thông báo", isPresented: $showingPrePrompt) {
            Button("Huỷ", role: .cancel) {}
            Button("Đồng ý") {
                Task { await notificationService.requestPermission() }
            }
        } message: {
            Text("Cho phép ToeicHelper gửi thông báo để nhắc bạn luyện nghe hằng ngày và báo nội dung mới.")
        }
    }

    private var statusText: String {
        switch notificationService.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return "Đã bật"
        case .denied:
            return "Đã từ chối"
        case .notDetermined:
            return "Chưa xin quyền"
        @unknown default:
            return "Không xác định"
        }
    }

    private static func makeTime(hour: Int, minute: Int) -> Date {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? .now
    }
}

#Preview {
    NavigationStack {
        NotificationSettingsView()
    }
}
