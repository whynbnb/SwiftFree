import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section {
                Picker(settings.text("Theme", zh: "主题"), selection: themeBinding) {
                    Text(settings.text("System", zh: "跟随系统")).tag(AppTheme.system)
                    Text(settings.text("Light", zh: "浅色")).tag(AppTheme.light)
                    Text(settings.text("Dark", zh: "深色")).tag(AppTheme.dark)
                }
                .pickerStyle(.segmented)
            } header: {
                Text(settings.text("Appearance", zh: "外观"))
            }

            Section {
                Picker(settings.text("Language", zh: "语言"), selection: languageBinding) {
                    Text(settings.text("System", zh: "跟随系统")).tag(AppLanguage.system)
                    Text("中文").tag(AppLanguage.chinese)
                    Text("English").tag(AppLanguage.english)
                }
                .pickerStyle(.segmented)
            } header: {
                Text(settings.text("Interface", zh: "界面"))
            }

            Section {
                Toggle(
                    settings.text("Show memory and swap bars", zh: "显示内存与 Swap 进度条"),
                    isOn: $settings.showUsageBars
                )
                Toggle(
                    settings.text("Show memory pressure", zh: "显示内存压力"),
                    isOn: $settings.showMemoryPressure
                )
                Toggle(
                    settings.text("Show vm_stat", zh: "显示 vm_stat"),
                    isOn: $settings.showVMStat
                )
                Text(
                    settings.text(
                        "Controls the memory and swap bars on the Overview. The vm_stat switch also hides the sidebar page and the Overview summary.",
                        zh: "控制概览中的内存与 Swap 进度条；vm_stat 开关同时隐藏侧边栏页面与概览摘要。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } header: {
                Text(settings.text("Display", zh: "显示"))
            }

            Section {
                Stepper(value: $settings.processTopCount, in: 1...200) {
                    Text(
                        settings.text(
                            "Top processes: \(settings.processTopCount)",
                            zh: "进程显示数量：\(settings.processTopCount)"
                        )
                    )
                }
                Text(
                    settings.text(
                        "Number of rows on the Processes page. Default is 15.",
                        zh: "进程页面显示的行数，默认 15。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } header: {
                Text(settings.text("Processes", zh: "进程"))
            }

            Section {
                Toggle(
                    settings.text("Show menu bar icon", zh: "显示菜单栏图标"),
                    isOn: $settings.menuBarEnabled
                )
                Text(
                    settings.text(
                        "When off, SwiftFree leaves the menu bar and quits after the last window closes.",
                        zh: "关闭后不再占用菜单栏，关闭最后一个窗口即退出。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } header: {
                Text(settings.text("Menu Bar", zh: "菜单栏"))
            }
        }
        .formStyle(.grouped)
        .padding(20)
        .frame(width: 460, height: 740)
        .navigationTitle(settings.text("Settings", zh: "设置"))
    }

    private var themeBinding: Binding<AppTheme> {
        Binding(
            get: { settings.theme },
            set: { settings.theme = $0 }
        )
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { settings.language },
            set: { settings.language = $0 }
        )
    }
}
