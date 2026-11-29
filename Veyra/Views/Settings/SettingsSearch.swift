import Foundation

/// Lightweight settings search (REQ-SET-001 P1).
///
/// Matching runs against both the `en` and `zh-Hans` catalog values so a Chinese
/// keyword finds an item even when the UI is English, and vice versa.
struct SettingsSearchEntry: Identifiable, Hashable {
    let id: String
    let tab: SettingsTab
    let titleKey: String
    /// Card key to highlight after navigation. `nil` means "just open the page".
    let itemKey: String?
    let keywords: [String]
}

enum SettingsSearchIndex {
    static let entries: [SettingsSearchEntry] = [
        // Page titles
        page(.general, "general 通用 偏好 设置"),
        page(.appearance, "appearance 外观 主题 颜色 theme color"),
        page(.notifications, "notifications 通知 提醒 reminder alert"),
        page(.shortcuts, "shortcuts 快捷键 键盘 keyboard hotkey"),
        page(.calendar, "calendar 日历 schedule schedule"),
        page(.focus, "focus 专注 番茄 pomodoro timer"),
        page(.habits, "habits 习惯 habit checkin 打卡"),
        page(.data, "data 数据 导出 导入 备份 export import backup"),
        page(.about, "about 关于 版本 version license update"),

        // General
        item(.general, "settings.section.language", "settings.section.language",
             "language 语言 english chinese 英文 中文"),
        item(.general, "settings.timeFormat", "settings.section.region",
             "time format 时间格式 12 24 hour 小时"),
        item(.general, "settings.weekStart", "settings.section.region",
             "week start 周起始日 星期 sunday monday saturday 周日 周一 周六"),
        item(.general, "settings.defaultList", "settings.section.region",
             "default list 默认清单 inbox project 收件箱"),
        item(.general, "settings.reset", "settings.reset",
             "reset restore defaults 恢复默认 重置"),

        // Appearance
        item(.appearance, "settings.appearance.theme", "settings.appearance.theme",
             "appearance theme light dark system 浅色 深色 跟随系统"),
        item(.appearance, "settings.appearance.accent", "settings.appearance.accent",
             "accent color 强调色 颜色 indigo blue teal green orange pink"),
        item(.appearance, "settings.appearance.fontSize", "settings.appearance.fontSize",
             "font size text size 字体大小 文字 小 标准 大"),

        // Notifications
        item(.notifications, "settings.notifications.permission", "settings.notifications.permission",
             "permission 权限 authorized denied allow 允许 拒绝"),
        item(.notifications, "settings.notifications.allDayTime", "settings.notifications.defaults",
             "all-day time 全天 提醒时间 morning 早上"),
        item(.notifications, "settings.notifications.timedLead", "settings.notifications.defaults",
             "reminder lead 提前 提前量 分钟 minutes before"),
        item(.notifications, "settings.notifications.style", "settings.notifications.behavior",
             "notification style 通知样式 横幅 banner 无 none"),
        item(.notifications, "settings.notifications.sound", "settings.notifications.behavior",
             "sound 声音 静音 mute"),
        item(.notifications, "settings.notifications.badge", "settings.notifications.behavior",
             "dock badge 角标 today open tasks 今日 未完成"),
        item(.notifications, "settings.notifications.test", "settings.notifications.test",
             "test notification 测试通知 send 发送"),

        // Shortcuts
        item(.shortcuts, "settings.shortcuts.domain.global", "settings.shortcuts.domain.global",
             "global shortcuts 全局 快捷键 toggle sidebar calendar search"),
        item(.shortcuts, "settings.shortcuts.domain.task", "settings.shortcuts.domain.task",
             "task shortcuts 任务 新建 删除 不做 new delete"),
        item(.shortcuts, "settings.shortcuts.domain.navigation", "settings.shortcuts.domain.navigation",
             "navigation shortcuts 导航 inbox today upcoming all 收件箱 今天 最近"),
        item(.shortcuts, "settings.shortcuts.domain.view", "settings.shortcuts.domain.view",
             "view shortcuts 视图 print 打印"),
        item(.shortcuts, "settings.shortcuts.domain.edit", "settings.shortcuts.domain.edit",
             "edit shortcuts 编辑 undo redo save 撤销 重做 保存"),
        item(.shortcuts, "settings.shortcuts.resetAll", "settings.shortcuts.resetAll",
             "reset all shortcuts 恢复全部快捷键 默认"),

        // Calendar
        item(.calendar, "settings.calendar.defaultView", "settings.calendar.general",
             "calendar default view 日历默认视图 month week day agenda 月 周 日 议程"),
        item(.calendar, "settings.weekStart", "settings.calendar.general",
             "calendar week start 日历周起始日 星期"),
        item(.calendar, "settings.calendar.showCompleted", "settings.calendar.general",
             "show completed 显示已完成 completed done"),
        item(.calendar, "settings.calendar.timezone", "settings.calendar.location",
             "time zone 时区 timezone"),

        // Focus
        item(.focus, "settings.focus.pomodoro", "settings.focus.durations",
             "focus duration pomodoro 专注时长 番茄 分钟 minutes"),
        item(.focus, "settings.focus.shortBreak", "settings.focus.durations",
             "short break 短休息 分钟 minutes"),
        item(.focus, "settings.focus.longBreak", "settings.focus.durations",
             "long break 长休息 分钟 minutes"),
        item(.focus, "settings.focus.autoStartBreak", "settings.focus.behavior",
             "auto start break 自动开始休息"),
        item(.focus, "settings.focus.menuBar", "settings.focus.behavior",
             "menu bar 菜单栏 icon 图标"),

        // Habits
        item(.habits, "settings.habits.reminderTime", "settings.habits.defaults",
             "habit reminder time 习惯提醒时间 默认"),
        item(.habits, "settings.habits.dailyGoal", "settings.habits.defaults",
             "daily goal 每日目标 target 目标 次"),

        // Data
        item(.data, "settings.data", "settings.data",
             "export backup restore import csv ical 数据 导出 备份 恢复 导入"),
        item(.data, "settings.data.export", "settings.data", "export 导出 markdown csv txt ical"),
        item(.data, "settings.data.importCSV", "settings.data", "import csv 导入 csv"),
        item(.data, "settings.data.importICal", "settings.data", "import ical 导入 ical 日历"),
        item(.data, "settings.data.backup", "settings.data", "backup 备份"),
        item(.data, "settings.data.restore", "settings.data", "restore 恢复"),
        item(.data, "settings.privacy", "settings.privacy",
             "privacy 隐私 local 本地 data location 数据位置"),

        // About
        item(.about, "settings.about.license", "settings.about.license",
             "license 许可 mit copyright 版权"),
        item(.about, "settings.about.updates", "settings.about.updates",
             "update 更新 check for updates 检查更新 version 版本"),
        item(.about, "settings.about.acknowledgements", "settings.about.acknowledgements",
             "acknowledgements 致谢 thanks"),
        item(.about, "settings.about.diagnostics", "settings.about.diagnostics",
             "diagnostics 诊断 日志 log export 导出")
    ]

    private static func page(_ tab: SettingsTab, _ keywords: String) -> SettingsSearchEntry {
        SettingsSearchEntry(
            id: "page.\(tab.rawValue)",
            tab: tab,
            titleKey: tab.titleKey,
            itemKey: nil,
            keywords: keywords.split(separator: " ").map(String.init)
        )
    }

    private static func item(
        _ tab: SettingsTab,
        _ titleKey: String,
        _ itemKey: String?,
        _ keywords: String
    ) -> SettingsSearchEntry {
        SettingsSearchEntry(
            id: "\(tab.rawValue).\(titleKey)",
            tab: tab,
            titleKey: titleKey,
            itemKey: itemKey,
            keywords: keywords.split(separator: " ").map(String.init)
        )
    }

    static func search(_ rawQuery: String) -> [SettingsSearchEntry] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return [] }

        let en = enTable
        let zh = zhTable

        return entries.filter { entry in
            let values = [en[entry.titleKey], zh[entry.titleKey]].compactMap { $0 }
            if values.contains(where: { $0.lowercased().contains(query) }) {
                return true
            }
            return entry.keywords.contains { $0.lowercased().contains(query) }
        }
    }

    private static let enTable = table("en")
    private static let zhTable = table("zh-Hans")

    private static func table(_ localization: String) -> [String: String] {
        guard let path = Bundle.main.path(
            forResource: "Localizable",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: localization
        ),
        let values = NSDictionary(contentsOfFile: path) as? [String: String] else {
            return [:]
        }
        return values
    }
}
