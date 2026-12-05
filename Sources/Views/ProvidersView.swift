import SwiftUI

struct ProvidersView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @State private var showAdd = false
    @State private var editing: ProviderConfig?
    @State private var testingID: UUID?
    @State private var testResult: String?
    @State private var showTestResult = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("API Key 只保存在本机 Keychain 里，不会上传到任何服务器，也不会写进代码。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(providerStore.configs) { config in
                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                StatusDot(state: config.hasKey ? .ok : .missing)
                                Text(config.name)
                                    .font(.headline)
                                Text(config.kind.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Menu {
                                    Button("编辑") { editing = config }
                                    Button("测试连接") { test(config) }
                                    Button("删除", role: .destructive) { providerStore.deleteProvider(config) }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                }
                            }
                            Text("模型：\(config.model)")
                                .font(.subheadline)
                            Text(config.baseURL)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            HStack {
                                Text(config.hasKey ? "API Key 已保存" : "未填写 API Key")
                                    .font(.caption)
                                    .foregroundStyle(config.hasKey ? .green : .orange)
                                Spacer()
                                if testingID == config.id {
                                    ProgressView()
                                } else {
                                    Button("测试连接") { test(config) }
                                        .font(.caption.bold())
                                        .disabled(!config.hasKey)
                                }
                            }
                        }
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
                if providerStore.configs.isEmpty {
                    Section {
                        Text("还没有供应商。点右上角 + 添加第一个，例如 DeepSeek 或 OpenAI。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("模型管理")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack { ProviderEditView(config: nil) }
            }
            .sheet(item: $editing) { config in
                NavigationStack { ProviderEditView(config: config) }
            }
            .alert("测试结果", isPresented: $showTestResult) {
                Button("好", role: .cancel) {}
            } message: {
                Text(testResult ?? "")
            }
        }
    }

    private func test(_ config: ProviderConfig) {
        testingID = config.id
        Task {
            let result = await providerStore.testConnection(config)
            testingID = nil
            switch result {
            case .success(let message):
                testResult = "\(config.name)（\(config.model)）：\(message)"
            case .failure(let error):
                testResult = "\(config.name)：\((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)"
            }
            showTestResult = true
        }
    }
}

struct ProviderEditView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @Environment(\.dismiss) private var dismiss

    let existing: ProviderConfig?
    @State private var kind: ProviderKind = .deepSeek
    @State private var name = ""
    @State private var baseURL = ""
    @State private var model = ""
    @State private var apiKey = ""
    @State private var maxTokens = 4096.0
    @State private var temperature = 0.7

    init(config: ProviderConfig?) {
        self.existing = config
        if let config {
            _kind = State(initialValue: config.kind)
            _name = State(initialValue: config.name)
            _baseURL = State(initialValue: config.baseURL)
            _model = State(initialValue: config.model)
            _maxTokens = State(initialValue: Double(config.maxTokens))
            _temperature = State(initialValue: config.temperature)
        }
    }

    var body: some View {
        Form {
            Section("供应商") {
                Picker("服务商", selection: $kind) {
                    ForEach(ProviderKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
                .onChange(of: kind) { _, newKind in
                    if existing == nil {
                        name = newKind.displayName
                        baseURL = newKind.defaultBaseURL
                        model = newKind.defaultModels.first ?? ""
                    }
                }
                TextField("名称", text: $name)
                TextField("Base URL", text: $baseURL)
                    .autocapitalization(.none)
                    .keyboardType(.URL)
                TextField("模型名称", text: $model)
                    .autocapitalization(.none)
                Text(kind.keyHelp)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("API Key") {
                SecureField("粘贴 API Key", text: $apiKey)
                    .autocapitalization(.none)
                if let existing, existing.hasKey {
                    Text("已保存过 Key；留空表示不修改，填新值会覆盖。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("清除已保存的 Key", role: .destructive) {
                    if let existing { providerStore.clearKey(for: existing) }
                }
                .disabled(!(existing?.hasKey ?? false))
            }
            Section("参数") {
                Stepper("最大输出 tokens：\(Int(maxTokens))", value: $maxTokens, in: 256...32000, step: 256)
                HStack {
                    Text("温度：\(temperature, specifier: "%.1f")")
                    Slider(value: $temperature, in: 0...1, step: 0.1)
                }
            }
        }
        .navigationTitle(existing == nil ? "添加供应商" : "编辑供应商")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("保存") { save() }
                    .bold()
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || model.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear {
            if existing == nil {
                name = kind.displayName
                baseURL = kind.defaultBaseURL
                model = kind.defaultModels.first ?? ""
            }
        }
    }

    private func save() {
        let config = ProviderConfig(
            id: existing?.id ?? UUID(),
            kind: kind,
            name: name.trimmingCharacters(in: .whitespaces),
            baseURL: baseURL.trimmingCharacters(in: .whitespaces),
            model: model.trimmingCharacters(in: .whitespaces),
            maxTokens: Int(maxTokens),
            temperature: temperature
        )
        if existing == nil {
            providerStore.addProvider(config)
        } else {
            providerStore.updateProvider(config)
        }
        if !apiKey.isEmpty {
            providerStore.setKey(apiKey, for: config)
        }
        dismiss()
    }
}
