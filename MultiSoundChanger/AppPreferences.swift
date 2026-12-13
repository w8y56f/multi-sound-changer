import AppKit
import SwiftUI

enum AppAppearance: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum AppLanguage: String, CaseIterable {
    case system = "System"
    case english = "English"
    case chinese = "中文"

    static func preferredLanguage(in identifiers: [String]) -> AppLanguage {
        for identifier in identifiers {
            switch Locale(identifier: identifier).language.languageCode?.identifier {
            case "zh": return .chinese
            case "en": return .english
            default: continue
            }
        }
        return .english
    }
}

enum MenuBarIconStyle: String, CaseIterable {
    case badge = "A"
    case speakerAndM = "B"
    case system = "C"
    case cutoutM = "H"

    var title: String {
        switch self {
        case .badge: "Cutout Badge"
        case .speakerAndM: "Speaker and M"
        case .system: "System Style"
        case .cutoutM: "Speaker with Cutout M"
        }
    }
}

enum VolumeFeedbackPosition: String, CaseIterable {
    case center, lowerCenter, bottom

    var label: String {
        switch self {
        case .center: "Center"
        case .lowerCenter: "Lower Center"
        case .bottom: "Bottom"
        }
    }
}

@MainActor
final class AppPreferences: ObservableObject {
    static let shared = AppPreferences()

    @Published var appearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: "appAppearance")
            applyAppearance()
        }
    }

    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "appLanguage") }
    }

    @Published var menuBarIconStyle: MenuBarIconStyle {
        didSet { UserDefaults.standard.set(menuBarIconStyle.rawValue, forKey: "menuBarIconStyle") }
    }

    @Published var volumeFeedbackPosition: VolumeFeedbackPosition {
        didSet { UserDefaults.standard.set(volumeFeedbackPosition.rawValue, forKey: "volumeFeedbackPosition") }
    }

    @Published var showsVolumeAdjustmentPopup: Bool {
        didSet {
            UserDefaults.standard.set(showsVolumeAdjustmentPopup, forKey: "showVolumeFeedback")
            if !showsVolumeAdjustmentPopup { VolumeFeedbackWindow.shared.hide() }
        }
    }

    @Published var playsVolumeAdjustmentSound: Bool {
        didSet {
            UserDefaults.standard.set(playsVolumeAdjustmentSound, forKey: "playsVolumeAdjustmentSound")
            if !playsVolumeAdjustmentSound { VolumeAdjustmentSound.shared.stop() }
        }
    }

    private init() {
        let defaults = UserDefaults.standard
        showsVolumeAdjustmentPopup = defaults.object(forKey: "showVolumeFeedback") as? Bool ?? true
        playsVolumeAdjustmentSound = defaults.object(forKey: "playsVolumeAdjustmentSound") as? Bool ?? true
        appearance = defaults.string(forKey: "appAppearance").flatMap(AppAppearance.init(rawValue:)) ?? .system
        language = defaults.string(forKey: "appLanguage").flatMap(AppLanguage.init(rawValue:)) ?? .system
        menuBarIconStyle = defaults.string(forKey: "menuBarIconStyle")
            .flatMap(MenuBarIconStyle.init(rawValue:)) ?? .cutoutM
        volumeFeedbackPosition = defaults.string(forKey: "volumeFeedbackPosition")
            .flatMap(VolumeFeedbackPosition.init(rawValue:)) ?? .lowerCenter
    }

    func applyAppearance() {
        NSApp.appearance = appearance.appearance
    }

    func text(_ key: String, _ arguments: CVarArg...) -> String {
        let effectiveLanguage = language == .system ? AppLanguage.preferredLanguage(in: Locale.preferredLanguages) : language
        let value = effectiveLanguage == .chinese ? Self.chinese[key] ?? key : key
        return arguments.isEmpty ? value : String(format: value, arguments: arguments)
    }

    private static let chinese = [
        "Test Speakers…": "测试扬声器…",
        "Test Speakers": "测试扬声器",
        "Play Test Sound": "播放测试音",
        "Select an output with adjustable volume from the menu.": "请在菜单中选择可调节音量的输出设备。",
        "Set the volume so you can hear the test tone clearly. Stop any other audio and wait 10–15 seconds. Click Play Test Sound, or click or drag the volume slider and release it. Then play the tone again right away.\n\nThis test checks whether your speakers cut off the start of audio after a period of silence. Compare the two plays and listen for whether the first tone is cut short at the beginning or missing entirely.": "先把音量调到能清楚听见测试音的程度。停止播放其他声音，等 10–15 秒。点击「播放测试音」，或点击或拖动音量滑块后松开。紧接着再播放一次。\n\n这个测试用来检查扬声器在静默后是否会吞掉声音的开头。比较两次播放，听听第一声是否缺了开头，或者完全没响。",
        "Play Feedback Sound When Adjusting Volume": "调节音量时播放反馈音",
        "Settings": "设置",
        "General": "通用",
        "About": "关于",
        "Check for Updates…": "检查更新…",
        "Automatically Check for Updates": "自动检查更新",
        "Check Now": "立即检查",
        "Could Not Check for Updates": "检查更新失败",
        "Version %@ Is Available": "发现新版 %@",
        "No release notes were provided.": "此版本没有提供更新说明。",
        "Stop Checking for Updates Automatically": "不再自动检查更新",
        "You can turn automatic update checks back on in About.": "你可以在「关于」中重新开启自动检查更新。",
        "Install Update": "安装更新",
        "Later": "稍后",
        "Skip This Version": "跳过此版本",
        "Audio MIDI Setup…": "音频 MIDI 设置…",
        "Sound Settings…": "声音设置…",
        "Show or Hide System Sound Icon…": "显示或隐藏系统音量图标…",
        "Exit": "退出",
        "Settings…": "设置…",
        "Copy Device Name": "复制设备名称",
        "Copy device name: %@": "复制设备名称：%@",
        "Copied": "已复制",
        "Appearance": "外观",
        "Language": "语言",
        "Menu Bar Icon": "菜单栏图标",
        "Cutout Badge": "镂空徽标",
        "Speaker and M": "喇叭和 M",
        "System Style": "系统风格",
        "Speaker with Cutout M": "镂空 M 喇叭",
        "System": "跟随系统",
        "Light": "浅色",
        "Dark": "深色",
        "Quit Multi Sound Changer": "退出 Multi Sound Changer",
        "Quit Multi Sound Changer?": "退出 Multi Sound Changer？",
        "Quit": "退出",
        "Cancel": "取消",
        "Input": "输入",
        "Output": "输出",
        "No input devices": "没有输入设备",
        "No output devices": "没有输出设备",
        "Output Members": "输出成员",
        "Output Volume": "输出音量",
        "No connected output members": "没有已连接的输出成员",
        "Recording · Protected": "录音 · 受保护",
        "Volume unavailable": "音量不可调",
        "Volume for %@": "%@ 的音量",
        "Built-in": "内置",
        "Bluetooth": "蓝牙",
        "Virtual": "虚拟",
        "Aggregate": "聚合",
        "Device": "设备",
        "Open at Login": "登录时打开",
        "Allow Multi Sound Changer in Login Items to finish setup.": "请在系统的登录项中允许 Multi Sound Changer，以完成设置。",
        "Open Login Items Settings": "打开登录项设置",
        "Version %@ (%@)": "版本 %@（%@）",
        "Powered by Stone Wang": "由 Stone Wang 开发",
        "Volume Shortcuts": "音量快捷键",
        "Shortcut Group %d": "第 %d 组快捷键",
        "Increase Volume": "提高音量",
        "Decrease Volume": "降低音量",
        "Press shortcut…": "请按下快捷键…",
        "Not Set": "未设置",
        "Clear shortcut": "清除快捷键",
        "Clear %@ shortcut": "清除「%@」快捷键",
        "Step: %d percentage points": "步长：%d 个百分点",
        "Show Volume Adjustment Pop-up": "显示音量调节弹窗",
        "Pop-up Position": "弹窗位置",
        "Center": "屏幕中央",
        "Lower Center": "中央偏下",
        "Bottom": "屏幕底部",
        "Follows the current output. Skips BlackHole and unsupported devices. Keeps volume differences; stops the whole group at either limit.": "跟随当前输出，跳过 BlackHole 和音量不可调的设备。保留设备之间的音量差，任一设备到达上限或下限时，整组停止向该方向调整。",
        "Press Escape to cancel. Include Command, Control or Option.": "按 Esc 取消。组合键须包含 Command、Control 或 Option。",
        "Couldn’t initialize global shortcuts (%d).": "无法初始化全局快捷键（%d）。",
        "Global shortcuts are unavailable. Restart the app to retry.": "全局快捷键不可用，请重启应用后重试。",
        "This shortcut is already assigned to another volume binding.": "这组按键已绑定到另一个音量快捷键。",
        "Shortcut unavailable or already in use (%d). Choose another combination.": "快捷键不可用或已被占用（%d），请选择其他组合。",
        "Include Command, Control or Option in the shortcut.": "快捷键须包含 Command、Control 或 Option。",
        "Volume": "音量",
        "No current output device.": "当前没有输出设备。",
        "Current output does not support volume adjustment.": "当前输出不支持音量调节。",
        "Some devices couldn’t be adjusted. Showing current levels.": "部分设备调节失败，已显示当前音量。",
        "Linked upper limit reached.": "已达联动上限。",
        "Linked lower limit reached.": "已达联动下限。",
        "Some devices do not support volume adjustment.": "部分设备不支持音量调节。",
        "Unavailable": "不可用",
        "Couldn’t switch input": "无法切换输入设备",
        "Couldn’t switch output": "无法切换输出设备",
        "Couldn’t change volume": "无法调整音量",
        "Some devices couldn’t be adjusted": "部分设备调节失败"
    ]
}
