import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @EnvironmentObject private var historyStore: HistoryStore
    @AppStorage("glassmind.appearance") private var appearance = "system"
    @AppStorage("glassmind.glassEnabled") private var glassEnabled = true
    @AppStorage("glassmind.language") private var language = "system"
    @State private var showClearKeysConfirm = false
    @State private var showClearHistoryConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                Section("外观") {
                    Picker("主题", selection: $appearance) {
                        Text("跟随系统").tag("system")
                        Text("浅色").tag("light")
                        Text("深色").tag("dark")
                    }
                    Toggle("Liquid Glass 效果", isOn: $glassEnabled)
                    Text("关闭后界面使用普通半透明材质代替玻璃效果。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("语言") {
                    Picker("语言", selection: $language) {
                        Text("跟随系统").tag("system")
                        Text("简体中文").tag("zh-Hans")
                        Text("English").tag("en")
                    }
                    Text("切换语言后需要重启应用生效。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("API 与隐私") {
                    NavigationLink {
                        ProvidersView()
                    } label: {
                        Label("API 管理", systemImage: "key")
                    }
                    Button("清除全部 API Key", role: .destructive) {
                        showClearKeysConfirm = true
                    }
                    Button("清空历史记录", role: .destructive) {
                        showClearHistoryConfirm = true
                    }
                    Text("API Key 只保存在本机 Keychain。应用直接请求各供应商官方 API，不经过任何中转服务器。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text("1.0.0 (1)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("最低系统版本")
                        Spacer()
                        Text("iOS 18.0")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("许可证")
                        Spacer()
                        Text("MIT")
                            .foregroundStyle(.secondary)
                    }
                    Link("GitHub 仓库", destination: URL(string: "https://github.com/888hcf-spec/glassmind-ai")!)
                    Text("GlassMind AI 是一款开源的多 AI 圆桌讨论应用：多个模型围绕一个问题独立发言、交叉阅读、多轮辩论，最后由主持人总结。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .alert("清除全部 API Key？", isPresented: $showClearKeysConfirm) {
                Button("清除", role: .destructive) {
                    for config in providerStore.configs {
                        providerStore.clearKey(for: config)
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("所有供应商的 API Key 都会从 Keychain 删除，之后需要重新填写。")
            }
            .alert("清空历史记录？", isPresented: $showClearHistoryConfirm) {
                Button("清空", role: .destructive) {
                    for record in historyStore.records {
                        historyStore.delete(record)
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("全部讨论记录都会删除，且无法恢复。")
            }
        }
    }
}
