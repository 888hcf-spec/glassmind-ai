import Foundation

/// 统一协议层：所有供应商都通过它对话，UI 和辩论引擎不直接碰各家 API。
protocol AIProvider {
    var config: ProviderConfig { get }
    func stream(messages: [ChatMessage]) -> AsyncThrowingStream<ChatStreamEvent, Error>
    func test() async throws -> String
}

enum ProviderFactory {
    static func make(config: ProviderConfig) -> any AIProvider {
        switch config.kind.adapter {
        case .anthropic: return AnthropicProvider(config: config)
        case .gemini: return GeminiProvider(config: config)
        case .openAICompatible: return OpenAICompatibleProvider(config: config)
        }
    }
}

// MARK: - Shared JSON helpers

enum JSONUtil {
    static func object(from data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
    static func object(from text: String) -> [String: Any]? {
        guard let data = text.data(using: .utf8) else { return nil }
        return object(from: data)
    }
    static func encode(_ value: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: value)
    }
    static func string(_ dict: [String: Any], _ key: String) -> String? {
        dict[key] as? String
    }
    static func int(_ dict: [String: Any], _ key: String) -> Int? {
        if let n = dict[key] as? Int { return n }
        if let n = dict[key] as? NSNumber { return n.intValue }
        return nil
    }
    static func usage(from dict: [String: Any]) -> Usage? {
        guard let prompt = int(dict, "prompt_tokens"), let completion = int(dict, "completion_tokens") else { return nil }
        return Usage(promptTokens: prompt, completionTokens: completion, totalTokens: prompt + completion)
    }
}

// MARK: - OpenAI-compatible (OpenAI / DeepSeek / Qwen / Kimi / GLM / Grok / Mistral / OpenRouter / Groq / MiniMax / 千帆 / 豆包 / 混元 / SiliconFlow / ModelScope)

struct OpenAICompatibleProvider: AIProvider {
    let config: ProviderConfig

    private func apiKey() throws -> String {
        guard let key = KeychainStore.shared.load(forKey: config.keychainKey), !key.isEmpty else {
            throw APIError.missingAPIKey
        }
        return key
    }

    func stream(messages: [ChatMessage]) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let key = try apiKey()
                    guard let url = URL(string: config.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/chat/completions") else {
                        throw APIError.invalidURL
                    }
                    let body: [String: Any] = [
                        "model": config.model,
                        "messages": messages.map { ["role": $0.role.rawValue, "content": $0.content] },
                        "stream": true,
                        "temperature": config.temperature,
                        "max_tokens": config.maxTokens,
                        "stream_options": ["include_usage": true],
                    ]
                    let stream = APIClient.streamSSE(url: url, headers: ["Authorization": "Bearer \(key)"], body: try JSONUtil.encode(body))
                    for try await text in stream {
                        guard let obj = JSONUtil.object(from: text) else { continue }
                        if let usageDict = obj["usage"] as? [String: Any], let usage = JSONUtil.usage(from: usageDict) {
                            continuation.yield(.usage(usage))
                        }
                        guard let choices = obj["choices"] as? [[String: Any]],
                              let delta = choices.first?["delta"] as? [String: Any],
                              let content = delta["content"] as? String, !content.isEmpty else { continue }
                        continuation.yield(.delta(content))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func test() async throws -> String {
        var got = false
        let stream = stream(messages: [ChatMessage(role: .user, content: "Hi")])
        for try await event in stream {
            if case .delta = event { got = true; break }
        }
        return got ? "连接成功" : "连接成功（无返回内容）"
    }
}

// MARK: - Anthropic (Claude)：独立协议，不走 /chat/completions

struct AnthropicProvider: AIProvider {
    let config: ProviderConfig

    private func apiKey() throws -> String {
        guard let key = KeychainStore.shared.load(forKey: config.keychainKey), !key.isEmpty else {
            throw APIError.missingAPIKey
        }
        return key
    }

    func stream(messages: [ChatMessage]) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let key = try apiKey()
                    guard let url = URL(string: config.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/messages") else {
                        throw APIError.invalidURL
                    }
                    let system = messages.first(where: { $0.role == .system })?.content ?? ""
                    let rest = messages.filter { $0.role != .system }.map { ["role": $0.role.rawValue, "content": $0.content] }
                    var body: [String: Any] = [
                        "model": config.model,
                        "max_tokens": config.maxTokens,
                        "messages": rest,
                        "stream": true,
                    ]
                    if !system.isEmpty { body["system"] = system }
                    if config.temperature > 0 { body["temperature"] = config.temperature }
                    let headers = ["x-api-key": key, "anthropic-version": "2023-06-01"]
                    let stream = APIClient.streamSSE(url: url, headers: headers, body: try JSONUtil.encode(body))
                    for try await text in stream {
                        guard let obj = JSONUtil.object(from: text) else { continue }
                        let type = JSONUtil.string(obj, "type") ?? ""
                        if type == "message_start", let msg = obj["message"] as? [String: Any],
                           let usageDict = msg["usage"] as? [String: Any], let usage = JSONUtil.usage(from: usageDict) {
                            continuation.yield(.usage(usage))
                        }
                        if type == "content_block_delta",
                           let delta = obj["delta"] as? [String: Any],
                           let content = delta["text"] as? String, !content.isEmpty {
                            continuation.yield(.delta(content))
                        }
                        if type == "message_delta", let usageDict = obj["usage"] as? [String: Any],
                           let usage = JSONUtil.usage(from: usageDict) {
                            continuation.yield(.usage(usage))
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func test() async throws -> String {
        var got = false
        let stream = stream(messages: [ChatMessage(role: .user, content: "Hi")])
        for try await event in stream {
            if case .delta = event { got = true; break }
        }
        return got ? "连接成功" : "连接成功（无返回内容）"
    }
}

// MARK: - Google Gemini：独立协议

struct GeminiProvider: AIProvider {
    let config: ProviderConfig

    private func apiKey() throws -> String {
        guard let key = KeychainStore.shared.load(forKey: config.keychainKey), !key.isEmpty else {
            throw APIError.missingAPIKey
        }
        return key
    }

    func stream(messages: [ChatMessage]) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let key = try apiKey()
                    let base = config.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                    guard let url = URL(string: "\(base)/models/\(config.model):streamGenerateContent?alt=sse") else {
                        throw APIError.invalidURL
                    }
                    let system = messages.first(where: { $0.role == .system })?.content ?? ""
                    let contents = messages.filter { $0.role != .system }.map { msg -> [String: Any] in
                        let role = msg.role == .assistant ? "model" : "user"
                        return ["role": role, "parts": [["text": msg.content]]]
                    }
                    var body: [String: Any] = [
                        "contents": contents,
                        "generationConfig": ["temperature": config.temperature, "maxOutputTokens": config.maxTokens],
                    ]
                    if !system.isEmpty { body["systemInstruction"] = ["parts": [["text": system]]] }
                    let stream = APIClient.streamSSE(url: url, headers: ["x-goog-api-key": key], body: try JSONUtil.encode(body))
                    for try await text in stream {
                        guard let obj = JSONUtil.object(from: text) else { continue }
                        if let meta = obj["usageMetadata"] as? [String: Any],
                           let prompt = JSONUtil.int(meta, "promptTokenCount"),
                           let completion = JSONUtil.int(meta, "candidatesTokenCount") {
                            continuation.yield(.usage(Usage(promptTokens: prompt, completionTokens: completion, totalTokens: prompt + completion)))
                        }
                        guard let candidates = obj["candidates"] as? [[String: Any]],
                              let content = candidates.first?["content"] as? [String: Any],
                              let parts = content["parts"] as? [[String: Any]] else { continue }
                        for part in parts {
                            if let text = part["text"] as? String, !text.isEmpty {
                                continuation.yield(.delta(text))
                            }
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func test() async throws -> String {
        var got = false
        let stream = stream(messages: [ChatMessage(role: .user, content: "Hi")])
        for try await event in stream {
            if case .delta = event { got = true; break }
        }
        return got ? "连接成功" : "连接成功（无返回内容）"
    }
}
