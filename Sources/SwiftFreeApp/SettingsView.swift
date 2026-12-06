import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    @State private var launchAtLogin = LaunchAtLogin.State.disabled
    @State private var showLaunchError = false
    @State private var launchErrorMessage = ""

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
                    settings.text("Open at login", zh: "登录时启动"),
                    isOn: launchAtLoginBinding
                )

                switch launchAtLogin {
                case .enabled:
                    Text(
                        settings.text(
                            "SwiftFree opens automatically when you log in.",
                            zh: "登录 macOS 后会自动打开 SwiftFree。"
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                case .requiresApproval:
                    Text(
                        settings.text(
                            "macOS has registered SwiftFree, but it still needs your approval in System Settings.",
                            zh: "macOS 已登记 SwiftFree，但还需要在系统设置中允许。"
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                    Button(settings.text("Open Login Items…", zh: "打开登录项设置…")) {
                        LaunchAtLogin.openLoginItemsSettings()
                    }
                case .disabled:
                    if isInApplications {
                        Text(
                            settings.text(
                                "SwiftFree does not open at login.",
                                zh: "SwiftFree 目前不会在登录时打开。"
                            )
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    } else {
                        Text(
                            settings.text(
                                "Move SwiftFree to Applications before enabling this.",
                                zh: "启用前请先把 SwiftFree 移到“应用程序”文件夹。"
                            )
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    }
                }
            } header: {
                Text(settings.text("Startup", zh: "启动"))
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
                Picker(
                    settings.text("Menu bar shows", zh: "菜单栏显示"),
                    selection: $settings.menuBarMetric
                ) {
                    Text(settings.text("Memory usage", zh: "内存占用"))
                        .tag(MenuBarMetric.memory)
                    Text(settings.text("Memory pressure", zh: "内存压力"))
                        .tag(MenuBarMetric.pressure)
                }
                .pickerStyle(.segmented)
                Text(
                    settings.text(
                        "Usage colours: green up to 50%, orange 50–80%, red above 80%. Pressure colours: green normal, orange warning, red critical. The icon and number follow the same metric.",
                        zh: "占用口径：50% 及以下为绿色，50–80% 为橙色，高于 80% 为红色。压力口径：正常绿色、警告橙色、严重红色。图标与数字使用同一口径。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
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
        .frame(width: 460, height: 800)
        .navigationTitle(settings.text("Settings", zh: "设置"))
        .onAppear { refreshLaunchAtLogin() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshLaunchAtLogin()
        }
        .alert(
            settings.text("Could not change the login item", zh: "无法修改登录项"),
            isPresented: $showLaunchError
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(launchErrorMessage)
        }
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin == .enabled },
            set: { newValue in
                // The item is already registered and only needs approval;
                // toggling it again does not help, so send the user to System
                // Settings instead of raising a registration error.
                if newValue, launchAtLogin == .requiresApproval {
                    LaunchAtLogin.openLoginItemsSettings()
                    refreshLaunchAtLogin()
                    return
                }

                do {
                    launchAtLogin = try LaunchAtLogin.setEnabled(newValue)
                } catch {
                    launchErrorMessage = error.localizedDescription
                    showLaunchError = true
                    refreshLaunchAtLogin()
                }
            }
        )
    }

    private func refreshLaunchAtLogin() {
        launchAtLogin = LaunchAtLogin.state
    }

    /// `SMAppService` follows the bundle's current location, so a login item
    /// registered from `build/` would keep pointing there. Warn early instead
    /// of letting the user discover it after a reboot.
    private var isInApplications: Bool {
        let path = Bundle.main.bundlePath
        return path.hasPrefix("/Applications/")
            || path.hasPrefix(NSHomeDirectory() + "/Applications/")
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
