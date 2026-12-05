import Foundation

// MARK: - Provider kinds

enum AdapterKind: String, Codable, CaseIterable {
    case openAICompatible
    case anthropic
    case gemini
}

enum ProviderKind: String, Codable, CaseIterable, Identifiable {
    case openAI, anthropic, google, xAI, mistral, openRouter, groq
    case deepSeek, qwen, kimi, glm, minimax, qianfan, doubao, hunyuan, siliconFlow, modelScope

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .google: return "Google Gemini"
        case .xAI: return "xAI Grok"
        case .mistral: return "Mistral"
        case .openRouter: return "OpenRouter"
        case .groq: return "Groq"
        case .deepSeek: return "DeepSeek"
        case .qwen: return "通义千问"
        case .kimi: return "Moonshot Kimi"
        case .glm: return "智谱 GLM"
        case .minimax: return "MiniMax"
        case .qianfan: return "百度千帆"
        case .doubao: return "火山豆包"
        case .hunyuan: return "腾讯混元"
        case .siliconFlow: return "SiliconFlow"
        case .modelScope: return "ModelScope"
        }
    }

    var adapter: AdapterKind {
        switch self {
        case .anthropic: return .anthropic
        case .google: return .gemini
        default: return .openAICompatible
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openAI: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .google: return "https://generativelanguage.googleapis.com/v1beta"
        case .xAI: return "https://api.x.ai/v1"
        case .mistral: return "https://api.mistral.ai/v1"
        case .openRouter: return "https://openrouter.ai/api/v1"
        case .groq: return "https://api.groq.com/openai/v1"
        case .deepSeek: return "https://api.deepseek.com/v1"
        case .qwen: return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .kimi: return "https://api.moonshot.cn/v1"
        case .glm: return "https://open.bigmodel.cn/api/paas/v4"
        case .minimax: return "https://api.minimax.chat/v1"
        case .qianfan: return "https://qianfan.baidubce.com/v2"
        case .doubao: return "https://ark.cn-beijing.volces.com/api/v3"
        case .hunyuan: return "https://api.hunyuan.cloud.tencent.com/v1"
        case .siliconFlow: return "https://api.siliconflow.cn/v1"
        case .modelScope: return "https://api-inference.modelscope.cn/v1"
        }
    }

    var defaultModels: [String] {
        switch self {
        case .openAI: return ["gpt-5", "gpt-5-mini", "gpt-4o", "gpt-4o-mini"]
        case .anthropic: return ["claude-sonnet-4-5", "claude-opus-4-1", "claude-haiku-4-5"]
        case .google: return ["gemini-2.5-pro", "gemini-2.5-flash", "gemini-2.0-flash"]
        case .xAI: return ["grok-4", "grok-4-fast", "grok-3"]
        case .mistral: return ["mistral-large-latest", "mistral-medium-latest", "mistral-small-latest"]
        case .openRouter: return ["openai/gpt-5", "anthropic/claude-sonnet-4.5", "google/gemini-2.5-pro"]
        case .groq: return ["llama-3.3-70b-versatile", "openai/gpt-oss-120b", "moonshotai/kimi-k2-instruct"]
        case .deepSeek: return ["deepseek-chat", "deepseek-reasoner"]
        case .qwen: return ["qwen-plus", "qwen-turbo", "qwen-max"]
        case .kimi: return ["kimi-k2-0711-preview", "moonshot-v1-8k", "moonshot-v1-32k"]
        case .glm: return ["glm-4.6", "glm-4.5", "glm-4-flash"]
        case .minimax: return ["MiniMax-M2", "abab6.5s-chat"]
        case .qianfan: return ["ernie-4.5-turbo-128k", "ernie-3.5-8k"]
        case .doubao: return ["doubao-seed-1-6-251015", "doubao-seed-1-6-flash-250828"]
        case .hunyuan: return ["hunyuan-turbos-latest", "hunyuan-a13b"]
        case .siliconFlow: return ["Qwen/Qwen3-32B", "deepseek-ai/DeepSeek-V3.1"]
        case .modelScope: return ["Qwen/Qwen3-32B", "deepseek-ai/DeepSeek-V3.1"]
        }
    }

    var keyHelp: String {
        switch self {
        case .openAI: return "OpenAI API Key（sk-…），见 platform.openai.com"
        case .anthropic: return "Anthropic API Key（sk-ant-…），见 console.anthropic.com"
        case .google: return "Google AI Studio API Key，见 aistudio.google.com"
        case .xAI: return "xAI API Key，见 console.x.ai"
        case .mistral: return "Mistral API Key，见 console.mistral.ai"
        case .openRouter: return "OpenRouter API Key，见 openrouter.ai/keys"
        case .groq: return "Groq API Key，见 console.groq.com"
        case .deepSeek: return "DeepSeek API Key，见 platform.deepseek.com"
        case .qwen: return "阿里云百炼 API Key，见 bailian.console.aliyun.com"
        case .kimi: return "Moonshot API Key，见 platform.moonshot.cn"
        case .glm: return "智谱 API Key，见 open.bigmodel.cn"
        case .minimax: return "MiniMax API Key，见 platform.minimax.chat"
        case .qianfan: return "百度千帆 API Key（需在控制台开通对应模型）"
        case .doubao: return "火山方舟 API Key（接入点模型 ID 即模型名），见 console.volcengine.com/ark"
        case .hunyuan: return "腾讯混元 API Key，见 console.cloud.tencent.com/hunyuan"
        case .siliconFlow: return "SiliconFlow API Key，见 cloud.siliconflow.cn"
        case .modelScope: return "ModelScope API Key，见 modelscope.cn"
        }
    }
}

// MARK: - Provider configuration (API key itself lives in Keychain, never here)

struct ProviderConfig: Identifiable, Codable, Hashable {
    var id: UUID
    var kind: ProviderKind
    var name: String
    var baseURL: String
    var model: String
    var maxTokens: Int
    var temperature: Double
    var enabled: Bool

    init(id: UUID = UUID(), kind: ProviderKind, name: String? = nil, baseURL: String? = nil,
         model: String? = nil, maxTokens: Int = 4096, temperature: Double = 0.7, enabled: Bool = true) {
        self.id = id
        self.kind = kind
        self.name = name ?? kind.displayName
        self.baseURL = baseURL ?? kind.defaultBaseURL
        self.model = model ?? kind.defaultModels.first ?? ""
        self.maxTokens = maxTokens
        self.temperature = temperature
        self.enabled = enabled
    }

    var keychainKey: String { "provider-key-\(id.uuidString)" }
    var hasKey: Bool { KeychainStore.shared.hasValue(forKey: keychainKey) }
}

// MARK: - Chat types

enum ChatRole: String, Codable {
    case system, user, assistant
}

struct ChatMessage: Codable, Hashable {
    var role: ChatRole
    var content: String
}

struct Usage: Codable, Hashable {
    var promptTokens: Int
    var completionTokens: Int
    var totalTokens: Int
}

enum ChatStreamEvent {
    case delta(String)
    case usage(Usage)
}

// MARK: - Agent roles

struct AgentRole: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var title: String
    var systemPrompt: String
    var style: String
    var colorHex: String
    var symbol: String
    var providerConfigID: UUID?

    init(id: UUID = UUID(), name: String, title: String, systemPrompt: String,
         style: String = "理性、简洁", colorHex: String = "#4D6BFE", symbol: String = "brain",
         providerConfigID: UUID? = nil) {
        self.id = id
        self.name = name
        self.title = title
        self.systemPrompt = systemPrompt
        self.style = style
        self.colorHex = colorHex
        self.symbol = symbol
        self.providerConfigID = providerConfigID
    }

    static var defaultRoles: [AgentRole] {
        [
            AgentRole(name: "GPT", title: "主分析师", systemPrompt: "你是圆桌会议的主分析师，负责给出结构清晰、论据扎实的总体分析。", colorHex: "#10A37F", symbol: "chart.bar"),
            AgentRole(name: "Gemini", title: "技术分析师", systemPrompt: "你是技术分析师，聚焦技术可行性、实现路径和工程细节。", colorHex: "#4285F4", symbol: "cpu"),
            AgentRole(name: "Claude", title: "批判性思考者", systemPrompt: "你是批判性思考者，专门找出他人观点中的逻辑漏洞、隐含假设和事实疑问。", colorHex: "#D97757", symbol: "magnifyingglass"),
            AgentRole(name: "Grok", title: "反方辩论者", systemPrompt: "你是反方辩论者，主动提出反对意见、反例和替代方案，不怕唱反调。", colorHex: "#111111", symbol: "bolt"),
            AgentRole(name: "DeepSeek", title: "逻辑研究员", systemPrompt: "你是逻辑研究员，擅长严密推理、拆解论证链条、验证每一步逻辑。", colorHex: "#4D6BFE", symbol: "function"),
            AgentRole(name: "主持人", title: "Moderator", systemPrompt: "你是独立主持人，不站队，只负责归纳共识、指出争议、提炼最有说服力的论据和被推翻的错误观点，给出综合结论。", colorHex: "#8B5CF6", symbol: "person.2"),
        ]
    }
}

// MARK: - Debate

enum DebatePhase: String, Codable {
    case opening
    case debate
    case summary
}

struct DebateMessage: Identifiable, Codable, Hashable {
    var id: UUID
    var agentID: UUID?
    var agentName: String
    var agentTitle: String
    var round: Int
    var phase: DebatePhase
    var content: String
    var date: Date
    var usage: Usage?
    var isUser: Bool
    var isStreaming: Bool

    init(id: UUID = UUID(), agentID: UUID? = nil, agentName: String, agentTitle: String = "",
         round: Int, phase: DebatePhase, content: String, date: Date = Date(),
         usage: Usage? = nil, isUser: Bool = false, isStreaming: Bool = false) {
        self.id = id
        self.agentID = agentID
        self.agentName = agentName
        self.agentTitle = agentTitle
        self.round = round
        self.phase = phase
        self.content = content
        self.date = date
        self.usage = usage
        self.isUser = isUser
        self.isStreaming = isStreaming
    }
}

enum DebateStatus: String, Codable {
    case idle, running, paused, summarizing, finished, stopped, failed
}
