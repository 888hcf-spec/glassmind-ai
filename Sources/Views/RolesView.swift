import SwiftUI

struct RolesView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @State private var editing: AgentRole?
    @State private var showAdd = false

    var body: some View {
        List {
            Section {
                Text("每个角色是一位 AI 参与者：名字、身份、系统提示词和绑定的模型都可以改。圆桌开始时至少选 2 位。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(providerStore.roles) { role in
                GlassCard {
                    HStack(spacing: 12) {
                        AgentAvatar(role: role, size: 44)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(role.name)
                                .font(.headline)
                            Text(role.title)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(role.systemPrompt)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            if let configID = role.providerConfigID,
                               let config = providerStore.configs.first(where: { $0.id == configID }) {
                                Text("模型：\(config.name) · \(config.model)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("模型：自动选择已配置的供应商")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("编辑") { editing = role }
                            .font(.subheadline)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .swipeActions {
                    Button("删除", role: .destructive) {
                        providerStore.deleteRole(role)
                    }
                }
            }
        }
        .navigationTitle("角色管理")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack { RoleEditView(role: nil) }
        }
        .sheet(item: $editing) { role in
            NavigationStack { RoleEditView(role: role) }
        }
    }
}

struct RoleEditView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @Environment(\.dismiss) private var dismiss

    let existing: AgentRole?
    @State private var name = ""
    @State private var title = ""
    @State private var systemPrompt = ""
    @State private var style = "理性、简洁"
    @State private var symbol = "brain"
    @State private var colorHex = "#4D6BFE"
    @State private var providerConfigID: UUID?

    private let symbols = ["brain", "chart.bar", "cpu", "magnifyingglass", "bolt", "function", "person.2", "lightbulb", "scale.3d", "book"]
    private let colors = ["#4D6BFE", "#10A37F", "#4285F4", "#D97757", "#8B5CF6", "#EF4444", "#F59E0B", "#06B6D4"]

    init(role: AgentRole?) {
        self.existing = role
        if let role {
            _name = State(initialValue: role.name)
            _title = State(initialValue: role.title)
            _systemPrompt = State(initialValue: role.systemPrompt)
            _style = State(initialValue: role.style)
            _symbol = State(initialValue: role.symbol)
            _colorHex = State(initialValue: role.colorHex)
            _providerConfigID = State(initialValue: role.providerConfigID)
        }
    }

    var body: some View {
        Form {
            Section("身份") {
                TextField("名字，如 GPT", text: $name)
                TextField("身份，如 主分析师", text: $title)
                TextField("发言风格，如 理性、简洁", text: $style)
            }
            Section("系统提示词") {
                TextField("你是一位…", text: $systemPrompt, axis: .vertical)
                    .lineLimit(4...8)
            }
            Section("模型") {
                Picker("绑定供应商", selection: $providerConfigID) {
                    Text("自动选择").tag(nil as UUID?)
                    ForEach(providerStore.configs) { config in
                        Text("\(config.name) · \(config.model)").tag(Optional(config.id))
                    }
                }
                Text("不选则在辩论开始时自动用第一个已配置 API Key 的供应商。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("外观") {
                Picker("图标", selection: $symbol) {
                    ForEach(symbols, id: \.self) { symbol in
                        Image(systemName: symbol).tag(symbol)
                    }
                }
                .pickerStyle(.segmented)
                HStack {
                    ForEach(colors, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay(Circle().stroke(Color.primary, lineWidth: colorHex == hex ? 2 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle(existing == nil ? "新建角色" : "编辑角色")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("保存") { save() }
                    .bold()
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let role = AgentRole(
            id: existing?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespaces),
            title: title.trimmingCharacters(in: .whitespaces),
            systemPrompt: systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines),
            style: style.trimmingCharacters(in: .whitespaces),
            colorHex: colorHex,
            symbol: symbol,
            providerConfigID: providerConfigID
        )
        if existing == nil {
            providerStore.addRole(role)
        } else {
            providerStore.updateRole(role)
        }
        dismiss()
    }
}
