import SwiftUI

struct DebateView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @EnvironmentObject private var historyStore: HistoryStore
    @StateObject private var engine = DebateEngine()

    @State private var topic = ""
    @State private var selectedRoleIDs: Set<UUID> = []
    @State private var moderatorID: UUID?
    @State private var rounds = 3
    @State private var followUp = ""
    @State private var showRoles = false
    @State private var savedCurrentRun = false
    @State private var showSavedToast = false

    private var selectedRoles: [AgentRole] {
        providerStore.roles.filter { selectedRoleIDs.contains($0.id) }
    }

    private var moderator: AgentRole {
        providerStore.roles.first(where: { $0.id == moderatorID })
        ?? providerStore.roles.first(where: { $0.title == "Moderator" })
        ?? providerStore.roles.last!
    }

    private var canStartDebate: Bool {
        !topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && selectedRoleIDs.count >= 2
            && !providerStore.configs.filter(\.hasKey).isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if engine.status == .idle {
                    setupView
                } else {
                    timelineView
                }
            }
            .navigationTitle("AI 圆桌")
            .toolbar {
                if engine.status != .idle {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("新会议") { reset() }
                    }
                }
            }
            .sheet(isPresented: $showRoles) {
                NavigationStack { RolesView() }
            }
            .onAppear(perform: setupDefaults)
            .onChange(of: engine.status) { _, status in
                if status == .finished && !savedCurrentRun {
                    savedCurrentRun = true
                    historyStore.save(topic: engine.topic, rounds: engine.rounds,
                                      participants: engine.participants, messages: engine.messages)
                    showSavedToast = true
                }
            }
        }
    }

    // MARK: - Setup

    private var setupView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("讨论主题")
                            .font(.headline)
                        TextField("例如：未来五年人工智能行业最值得发展的方向是什么？", text: $topic, axis: .vertical)
                            .lineLimit(3...6)
                            .textFieldStyle(.plain)
                            .padding(12)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("参与者（\(selectedRoleIDs.count)/8）")
                                .font(.headline)
                            Spacer()
                            Button("管理角色") { showRoles = true }
                                .font(.subheadline)
                        }
                        Text("至少选 2 个，最多 8 个。每个参与者用自己的模型和提示词独立发言。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ForEach(providerStore.roles) { role in
                            Button {
                                toggleRole(role)
                            } label: {
                                HStack {
                                    AgentAvatar(role: role, size: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(role.name).font(.subheadline.bold())
                                        Text(role.title).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: selectedRoleIDs.contains(role.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedRoleIDs.contains(role.id) ? Color.accentColor : Color.secondary)
                                }
                                .padding(10)
                                .liquidGlass(cornerRadius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("主持人")
                                .font(.headline)
                            Spacer()
                            Picker("主持人", selection: $moderatorID) {
                                ForEach(providerStore.roles) { role in
                                    Text(role.name).tag(Optional(role.id))
                                }
                            }
                            .pickerStyle(.menu)
                        }
                        Stepper("辩论轮次：\(rounds) 轮", value: $rounds, in: 1...10)
                        Text("每轮每个参与者都会读到之前全部发言再反驳。轮次越多讨论越深入，用量也越多。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if providerStore.configs.filter(\.hasKey).isEmpty {
                    GlassCard {
                        Label("还没有配置可用的模型：请先去「模型」页填写至少一个供应商的 API Key。", systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    startDebate()
                } label: {
                    Text("开始圆桌会议")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(canStartDebate ? Color.accentColor : Color.gray, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(!canStartDebate)
            }
            .padding()
        }
    }

    // MARK: - Timeline

    private var timelineView: some View {
        VStack(spacing: 0) {
            // 状态条
            HStack(spacing: 8) {
                statusPill
                if let current = engine.currentAgentName {
                    Text("\(current) 正在发言…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if engine.totalUsage.totalTokens > 0 {
                    Text("\(engine.totalUsage.totalTokens) tokens")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(engine.messages) { message in
                            messageCard(message)
                                .id(message.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: engine.messages.count) { _, _ in
                    if let last = engine.messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
                .onChange(of: engine.messages.last?.content) { _, _ in
                    if let last = engine.messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            // 控制区
            VStack(spacing: 10) {
                if engine.isRunning {
                    HStack(spacing: 12) {
                        if engine.status == .paused {
                            Button { engine.resume() } label: {
                                Label("继续", systemImage: "play.fill")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .liquidGlassCapsule()
                            }
                        } else {
                            Button { engine.pause() } label: {
                                Label("暂停", systemImage: "pause.fill")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .liquidGlassCapsule()
                            }
                        }
                        Button(role: .destructive) { engine.stop() } label: {
                            Label("终止", systemImage: "stop.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .liquidGlassCapsule()
                        }
                    }
                } else if engine.status == .finished {
                    HStack(spacing: 12) {
                        ShareLink(item: engine.exportMarkdown()) {
                            Label("导出 Markdown", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .liquidGlassCapsule()
                        }
                        Button { engine.continueDebate() } label: {
                            Label("继续辩论", systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .liquidGlassCapsule()
                        }
                    }
                }
                // 用户中途加入
                HStack(spacing: 8) {
                    TextField("加入讨论…", text: $followUp, axis: .vertical)
                        .lineLimit(1...3)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .liquidGlassCapsule()
                    Button {
                        engine.addUserMessage(followUp)
                        followUp = ""
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.accentColor, in: Circle())
                    }
                    .disabled(followUp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding()
        }
        .alert("已保存", isPresented: $showSavedToast) {
            Button("好", role: .cancel) {}
        } message: {
            Text("这场讨论已保存到历史记录。")
        }
    }

    private var statusPill: some View {
        let text: String
        switch engine.status {
        case .idle: text = "未开始"
        case .running: text = "讨论中 · 第 \(engine.currentRound) 轮"
        case .paused: text = "已暂停"
        case .summarizing: text = "主持人总结中"
        case .finished: text = "已完成"
        case .stopped: text = "已终止"
        case .failed: text = "失败"
        }
        return Text(text)
            .font(.caption.bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .liquidGlassCapsule()
    }

    private func messageCard(_ message: DebateMessage) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if message.isUser {
                        Image(systemName: "person.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.accentColor)
                    } else if let role = providerStore.roles.first(where: { $0.id == message.agentID }) {
                        AgentAvatar(role: role, size: 32)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(message.agentName)
                            .font(.subheadline.bold())
                        Text(message.phase == .summary ? "主持人总结" : message.isUser ? "用户" : "\(message.agentTitle) · 第 \(message.round) 轮")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    UsageBadge(usage: message.usage)
                }
                if message.content.isEmpty && message.isStreaming {
                    ProgressView()
                        .progressViewStyle(.circular)
                } else {
                    RichTextView(text: message.content)
                }
                if message.isStreaming {
                    Text("输入中…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Actions

    private func setupDefaults() {
        engine.providerConfigs = providerStore.configs
        if selectedRoleIDs.isEmpty {
            selectedRoleIDs = Set(providerStore.roles.prefix(4).map(\.id))
        }
        if moderatorID == nil {
            moderatorID = providerStore.roles.first(where: { $0.title == "Moderator" })?.id
                ?? providerStore.roles.last?.id
        }
    }

    private func toggleRole(_ role: AgentRole) {
        if selectedRoleIDs.contains(role.id) {
            selectedRoleIDs.remove(role.id)
        } else if selectedRoleIDs.count < 8 {
            selectedRoleIDs.insert(role.id)
        }
    }

    private func startDebate() {
        engine.topic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        engine.participants = selectedRoles
        engine.moderator = moderator
        engine.rounds = rounds
        engine.providerConfigs = providerStore.configs
        savedCurrentRun = false
        engine.start()
    }

    private func reset() {
        engine.stop()
        engine.messages = []
        engine.status = .idle
        engine.topic = ""
        topic = ""
        savedCurrentRun = false
    }
}
