import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @State private var searchText = ""
    @State private var renaming: DebateRecord?
    @State private var newName = ""

    private var filtered: [DebateRecord] {
        if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            return historyStore.records
        }
        return historyStore.records.filter { $0.topic.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                if historyStore.records.isEmpty {
                    Section {
                        Text("还没有讨论记录。完成一场圆桌会议后会自动保存在这里。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(filtered) { record in
                    NavigationLink {
                        HistoryDetailView(record: record)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(record.topic)
                                .font(.subheadline.bold())
                                .lineLimit(2)
                            Text("\(record.date.formatted(date: .abbreviated, time: .shortened)) · \(record.participantNames) · \(record.rounds) 轮")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                    .swipeActions {
                        Button("删除", role: .destructive) {
                            historyStore.delete(record)
                        }
                        Button("重命名") {
                            renaming = record
                            newName = record.topic
                        }
                        .tint(.blue)
                    }
                }
            }
            .navigationTitle("历史记录")
            .searchable(text: $searchText, prompt: "搜索讨论主题")
            .alert("重命名", isPresented: Binding(
                get: { renaming != nil },
                set: { if !$0 { renaming = nil } }
            )) {
                TextField("主题", text: $newName)
                Button("保存") {
                    if let record = renaming, !newName.trimmingCharacters(in: .whitespaces).isEmpty {
                        historyStore.rename(record, to: newName.trimmingCharacters(in: .whitespaces))
                    }
                    renaming = nil
                }
                Button("取消", role: .cancel) { renaming = nil }
            }
        }
    }
}

struct HistoryDetailView: View {
    let record: DebateRecord

    private var markdown: String {
        var lines: [String] = []
        lines.append("# 圆桌会议：\(record.topic)")
        lines.append("")
        lines.append("参与者：\(record.participantNames)｜轮次：\(record.rounds)｜时间：\(record.date.formatted(date: .abbreviated, time: .shortened))")
        lines.append("")
        for msg in record.messages where !msg.content.isEmpty {
            if msg.isUser {
                lines.append("## 用户")
            } else if msg.phase == .summary {
                lines.append("## 主持人总结")
            } else {
                lines.append("## \(msg.agentName)（\(msg.agentTitle)）· 第 \(msg.round) 轮")
            }
            lines.append("")
            lines.append(msg.content)
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                GlassCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(record.topic)
                            .font(.title3.bold())
                        Text("\(record.date.formatted(date: .abbreviated, time: .shortened)) · \(record.participantNames) · \(record.rounds) 轮")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(record.messages) { message in
                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(message.isUser ? "用户" : message.agentName)
                                    .font(.subheadline.bold())
                                Text(message.phase == .summary ? "主持人总结" : message.isUser ? "" : "\(message.agentTitle) · 第 \(message.round) 轮")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                UsageBadge(usage: message.usage)
                            }
                            RichTextView(text: message.content)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("讨论记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: markdown) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
    }
}
