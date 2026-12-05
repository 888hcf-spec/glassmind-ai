import Foundation
import SwiftUI

/// 多 AI 圆桌辩论引擎：真正的交叉阅读 + 多轮反驳，不是多模型同时回答。
/// 流程：独立观点（并发）→ 交叉阅读 → 多轮辩论（每轮每人都能看到之前全部发言）→ 主持人总结。
@MainActor
final class DebateEngine: ObservableObject {
@Published var topic: String = ""
@Published var participants: [AgentRole] = []
@Published var moderator: AgentRole = AgentRole.defaultRoles.last!
@Published var rounds: Int = 3
@Published var messages: [DebateMessage] = []
@Published var status: DebateStatus = .idle
@Published var currentAgentName: String?
@Published var errorMessage: String?
@Published var totalUsage = Usage(promptTokens: 0, completionTokens: 0, totalTokens: 0)

var providerConfigs: [ProviderConfig] = []

private var runTask: Task<Void, Never>?
private var paused = false

var isRunning: Bool { status == .running || status == .summarizing }
var canStart: Bool {!topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && participants.count >= 2 }

// MARK: - Control

func start() {
guard canStart else { return }
messages = []
totalUsage = Usage(promptTokens: 0, completionTokens: 0, totalTokens: 0)
errorMessage = nil
status = .running
paused = false
runTask = Task { await runFullDebate() }
}

func pause() {
paused = true
status = .paused
}

func resume() {
paused = false
if status == .paused { status = .running }
}

func stop() {
runTask?.cancel()
paused = false
status = .stopped
currentAgentName = nil
}

/// 用户中途加入讨论：发言会进入后续所有轮次的上下文。
func addUserMessage(_ text: String) {
let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
guard !trimmed.isEmpty else { return }
messages.append(DebateMessage(agentName: "我", agentTitle: "用户", round: currentRound, phase: .debate, content: trimmed, isUser: true))
}

/// 结束后继续辩论：以最新追问为题，再跑一轮辩论 + 一次总结。
func continueDebate() {
guard status == .finished else { return }
status = .running
paused = false
runTask = Task { await runExtraRoundAndSummary() }
}

var currentRound: Int {
messages.map(\.round).max() ?? 0
}

// MARK: - Full run

private func runFullDebate() async {
// 第一阶段：独立观点（并发调用，每人只看到原始问题）
await runOpeningRound()
guard !Task.isCancelled else { return }
// 第二至第四阶段：多轮交叉辩论
for round in 1...rounds {
guard !Task.isCancelled else { return }
await waitIfPaused()
guard !Task.isCancelled else { return }
await runDebateRound(round)
}
guard !Task.isCancelled else { return }
// 第五阶段：主持人总结
status = .summarizing
await runSummary()
if !Task.isCancelled {
status = messages.isEmpty ? .failed : .finished
if status == .failed { errorMessage = "没有产生任何发言，请检查模型配置和 API Key。" }
}
currentAgentName = nil
}

private func runExtraRoundAndSummary() async {
let round = currentRound + 1
await runDebateRound(round)
guard !Task.isCancelled else { return }
status = .summarizing
await runSummary()
if !Task.isCancelled { status = .finished }
currentAgentName = nil
}

// MARK: - Phases

private func runOpeningRound() async {
await withTaskGroup(of: Void.self) { group in
for agent in participants {
group.addTask { [weak self] in
guard let self else { return }
await self.speak(agent: agent, round: 0, phase: .opening, context: nil)
}
}
}
// 按参与者顺序整理开场发言
sortMessages()
}

private func runDebateRound(_ round: Int) async {
for agent in participants {
guard !Task.isCancelled else { return }
await waitIfPaused()
guard !Task.isCancelled else { return }
let context = transcriptText()
await speak(agent: agent, round: round, phase: .debate, context: context)
}
}

private func runSummary() async {
guard !Task.isCancelled else { return }
await waitIfPaused()
let context = transcriptText()
await speak(agent: moderator, round: currentRound, phase: .summary, context: context)
}

// MARK: - One speaking turn (streaming)

private func speak(agent: AgentRole, round: Int, phase: DebatePhase, context: String?) async {
guard let provider = provider(for: agent) else {
appendError(agent: agent, round: round, phase: phase, text: "没有绑定可用的模型配置，请在模型管理里配置 \(agent.name) 的供应商。")
return
}
let systemPrompt = systemPrompt(for: agent, phase: phase)
let userPrompt = userPrompt(phase: phase, context: context)
let chatMessages = [
ChatMessage(role: .system, content: systemPrompt),
ChatMessage(role: .user, content: userPrompt),
]
let messageID = UUID()
let message = DebateMessage(id: messageID, agentID: agent.id, agentName: agent.name,
agentTitle: agent.title, round: round, phase: phase,
content: "", isStreaming: true)
messages.append(message)
currentAgentName = agent.name
var fullText = ""
var usage: Usage?
do {
let stream = provider.stream(messages: chatMessages)
for try await event in stream {
try Task.checkCancellation()
switch event {
case .delta(let text):
fullText += text
updateMessage(id: messageID, content: fullText, isStreaming: true)
case .usage(let u):
usage = u
}
}
if fullText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
updateMessage(id: messageID, content: "（该模型没有返回内容）", isStreaming: false, usage: usage)
} else {
updateMessage(id: messageID, content: fullText, isStreaming: false, usage: usage)
}
if let usage {
totalUsage = Usage(promptTokens: totalUsage.promptTokens + usage.promptTokens,
completionTokens: totalUsage.completionTokens + usage.completionTokens,
totalTokens: totalUsage.totalTokens + usage.totalTokens)
}
} catch is CancellationError {
updateMessage(id: messageID, content: fullText.isEmpty ? "（已停止）" : fullText, isStreaming: false, usage: usage)
} catch {
let hint = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
updateMessage(id: messageID, content: fullText.isEmpty ? "调用失败：\(hint)" : fullText + "\n\n（调用中断：\(hint)）", isStreaming: false, usage: usage)
}
currentAgentName = nil
}

// MARK: - Prompts

private func systemPrompt(for agent: AgentRole, phase: DebatePhase) -> String {
var base = agent.systemPrompt
base += "\n发言风格：\(agent.style)。请用中文回答，结构清晰，控制在 300 字以内，除非问题需要更详细的展开。"
switch phase {
case .opening:
base += "\n你是圆桌会议的参与者。现在是独立观点阶段：只根据用户的问题独立发表观点，不要引用其他人的发言（你还看不到它们）。"
case .debate:
base += "\n现在是交叉辩论阶段：你能看到之前所有参与者（包括用户）的发言。请针对他人的观点给出支持理由、反对理由、逻辑漏洞、事实疑问或替代方案，观点要具体，引用对方原话来反驳，不要泛泛而谈，也不要重复自己之前的观点。"
case .summary:
base += "\n你是独立主持人。请根据全部讨论记录做总结，必须包含以下六部分：1）各模型共同认可的观点；2）存在争议的观点；3）最有说服力的论据；4）被推翻的错误观点；5）尚未解决的问题；6）最终综合结论。保持中立，不站队。"
}
return base
}

private func userPrompt(phase: DebatePhase, context: String?) -> String {
switch phase {
case .opening:
return "讨论主题：\(topic)"
case .debate:
return "讨论主题：\(topic)\n\n以下是目前为止的全部讨论记录（按时间顺序）：\n\(context ?? "（暂无记录）")\n\n请结合以上记录，针对其他参与者的观点发表你的看法：支持什么、反对什么、发现了哪些逻辑漏洞或事实疑问、有没有更好的替代方案。"
case .summary:
return "讨论主题：\(topic)\n\n全部讨论记录如下：\n\(context ?? "（暂无记录）")\n\n请按主持人要求输出六部分总结。"
}
}

private func transcriptText() -> String {
messages.filter {!$0.content.isEmpty && !$0.isStreaming}.map { msg in
if msg.isUser { return "用户：\(msg.content)" }
return "\(msg.agentName)（\(msg.agentTitle)）第 \(msg.round) 轮：\(msg.content)"
}.joined(separator: "\n\n")
}

// MARK: - Helpers

private func provider(for agent: AgentRole) -> (any AIProvider)? {
let config: ProviderConfig?
if let id = agent.providerConfigID, let found = providerConfigs.first(where: { $0.id == id && $0.enabled}) {
config = found
} else {
config = providerConfigs.first(where: { $0.enabled && $0.hasKey})
}
guard let config else { return nil }
guard KeychainStore.shared.load(forKey: config.keychainKey) != nil else { return nil }
return ProviderFactory.make(config: config)
}

private func waitIfPaused() async {
while paused && !Task.isCancelled {
try? await Task.sleep(nanoseconds: 300_000_000)
}
}

private func updateMessage(id: UUID, content: String, isStreaming: Bool, usage: Usage? = nil) {
guard let index = messages.firstIndex(where: { $0.id == id}) else { return }
messages[index].content = content
messages[index].isStreaming = isStreaming
if let usage { messages[index].usage = usage }
}

private func appendError(agent: AgentRole, round: Int, phase: DebatePhase, text: String) {
messages.append(DebateMessage(agentID: agent.id, agentName: agent.name, agentTitle: agent.title,
round: round, phase: phase, content: text))
}

private func sortMessages() {
// 开场发言按参与者顺序排列，时间线更清晰
let order = participants.map(\.id)
messages.sort { a, b in
let ai = order.firstIndex(of: a.agentID ?? UUID()) ?? Int.max
let bi = order.firstIndex(of: b.agentID ?? UUID()) ?? Int.max
if ai != bi { return ai < bi }
return a.date < b.date
}
}

// MARK: - Export

func exportMarkdown() -> String {
var lines: [String] = []
lines.append("# 圆桌会议：\(topic)")
lines.append("")
lines.append("参与者：\(participants.map { "\($0.name)（\($0.title)）" }.joined(separator: "、"))｜主持人：\(moderator.name)｜轮次：\(rounds)")
lines.append("")
for msg in messages where !msg.content.isEmpty {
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
if totalUsage.totalTokens > 0 {
lines.append("---")
lines.append("用量合计：\(totalUsage.totalTokens) tokens（输入 \(totalUsage.promptTokens) / 输出 \(totalUsage.completionTokens)）。仅供应商返回用量数据时统计。")
}
return lines.joined(separator: "\n")
}
}
