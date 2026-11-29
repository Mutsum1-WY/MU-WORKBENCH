import AudioToolbox
import Foundation
import UserNotifications

enum NotificationHelper {
    static let maxPendingBudget = 56
    static let windowDays = 14

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func playChime(level: Int) {
        guard level > 0 else { return }
        if let url = Bundle.main.url(forResource: "mu_chime", withExtension: "wav") {
            var soundID: SystemSoundID = 0
            if AudioServicesCreateSystemSoundID(url as CFURL, &soundID) == kAudioServicesNoError {
                AudioServicesPlaySystemSound(soundID)
                return
            }
        }
        AudioServicesPlaySystemSound(1007)
    }

    static func rescheduleAll(state: WorkbenchState, builtinHolidays: [String: HolidayEntry]) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard state.settings.remindOn else { return }

        let now = Date()
        var scheduled = 0
        let sound: UNNotificationSound? = state.settings.soundLevel > 0
            ? UNNotificationSound(named: UNNotificationSoundName("mu_chime.wav"))
            : nil

        for dayOffset in 0..<windowDays {
            guard scheduled < maxPendingBudget,
                  let day = TodoEngine.calendar.date(byAdding: .day, value: dayOffset, to: now) else { break }
            let dk = TodoEngine.formatDate(day)

            for t in state.todos where !t.remindTime.isEmpty {
                guard scheduled < maxPendingBudget else { break }
                guard TodoEngine.hitsOnDate(todo: t, dateKey: dk, state: state, builtin: builtinHolidays) else { continue }
                guard !TodoEngine.isDoneOnDate(todo: t, dateKey: dk) else { continue }
                let parts = t.remindTime.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { continue }
                var dc = TodoEngine.calendar.dateComponents([.year, .month, .day], from: day)
                dc.hour = parts[0]
                dc.minute = parts[1]
                dc.second = 0
                guard let fireDate = TodoEngine.calendar.date(from: dc), fireDate > now else { continue }

                let content = UNMutableNotificationContent()
                content.title = "MU 待办提醒"
                content.body = t.title
                if let sound { content.sound = sound }
                let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
                let req = UNNotificationRequest(identifier: "todo_\(t.id)_\(dk)", content: content, trigger: trigger)
                center.add(req)
                scheduled += 1
            }
        }

        if state.settings.summaryOn && !state.settings.summaryTime.isEmpty && scheduled < maxPendingBudget {
            let parts = state.settings.summaryTime.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                var dc = DateComponents()
                dc.hour = parts[0]
                dc.minute = parts[1]
                let content = UNMutableNotificationContent()
                content.title = "今日待办汇总"
                content.body = "打开 MU WORKBENCH 查看今天安排"
                if let sound { content.sound = sound }
                let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                center.add(UNNotificationRequest(identifier: "daily_summary", content: content, trigger: trigger))
            }
        }
    }
}
