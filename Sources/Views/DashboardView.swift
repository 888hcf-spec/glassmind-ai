import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @EnvironmentObject private var historyStore: HistoryStore
    @State private var showDebate = false

    private var configuredCount: Int {
        providerStore.configs.filter(\.hasKey).count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 欢迎区
                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("GlassMind AI")
                                .font(.system(.largeTitle, design: .serif).bold())
                            Text("多个 AI 模型组成的圆桌，让它们互相讨论、彼此反驳，最后由主持人给出结论。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 12) {
                                Button {
                                    showDebate = true
                                } label: {
                                    Label("创建圆桌会议", systemImage: "person.2.badge.plus")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                        .background(Color.accentColor, in: Capsule())
                                }
                                NavigationLink {
                                    ProvidersView()
                                } label: {
                                    Label("配置模型", systemImage: "key")
                                        .font(.headline)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                        .liquidGlassCapsule()
                                }
                            }
                            .padding(.top, 4)
                        }
                    }

                    // 模型状态
                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("模型连接状态")
                                .font(.headline)
                            if providerStore.configs.isEmpty {
                                Text("还没有配置任何模型供应商。先在「模型」页添加 API Key。")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(providerStore.configs) { config in
                                    HStack {
                                        StatusDot(state: config.hasKey ? .ok : .missing)
                                        Text(config.name)
                                            .font(.subheadline)
                                        Text(config.model)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(config.hasKey ? "已配置" : "未填 Key")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Text("已配置 \(configuredCount) / \(providerStore.configs.count) 个供应商")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // 最近的讨论
                    if !historyStore.records.isEmpty {
                        Text("最近的讨论")
                            .font(.headline)
                            .padding(.horizontal, 4)
                        ForEach(historyStore.records.prefix(3)) { record in
                            NavigationLink {
                                HistoryDetailView(record: record)
                            } label: {
                                GlassCard {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(record.topic)
                                            .font(.subheadline.bold())
                                            .lineLimit(2)
                                        Text("\(record.date.formatted(date: .abbreviated, time: .shortened)) · \(record.participantNames)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 快捷说明
                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("怎么用")
                                .font(.headline)
                            Text("1. 在「模型」页为每个供应商填写 API Key 并测试连接。\n2. 在「圆桌」页输入问题、选 2–8 个 AI 参与者、设置轮次。\n3. 它们会先独立发表观点，再多轮交叉辩论，最后由主持人总结。\n4. 讨论记录自动保存，可导出 Markdown。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("首页")
            .background {
                LinearGradient(colors: [Color.accentColor.opacity(0.08), Color.clear], startPoint: .top, endPoint: .center)
                    .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $showDebate) {
                DebateView()
            }
        }
    }
}
