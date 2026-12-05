import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case httpStatus(Int, String)
    case network(Error)
    case decoding(Error)
    case emptyResponse
    case cancelled
    case missingAPIKey

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "请求地址无效，请检查 Base URL。"
        case .httpStatus(let code, let body):
            let hint = Self.hint(for: code, body: body)
            return "请求失败（HTTP \(code)）。\(hint)"
        case .network(let error): return "网络错误：\(error.localizedDescription)"
        case .decoding(let error): return "返回数据解析失败：\(error.localizedDescription)"
        case .emptyResponse: return "服务器没有返回内容。"
        case .cancelled: return "请求已取消。"
        case .missingAPIKey: return "还没有填写 API Key，请先在模型管理里配置。"
        }
    }

    private static func hint(for code: Int, body: String) -> String {
        if code == 401 || code == 403 { return "API Key 可能错误或已过期，请检查后重试。" }
        if code == 402 || code == 429 { return "可能是余额不足或触发了限流，请稍后再试。" }
        if code == 404 { return "模型名或接口地址可能不对，请检查模型名称和 Base URL。" }
        if code >= 500 { return "服务商服务器出错，请稍后再试。" }
        let clean = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? "" : clean.prefix(200).description
    }
}

/// 带超时、重试、取消的网络层。日志中不输出请求头里的密钥。
enum APIClient {
    static let maxAttempts = 3

    /// SSE 流式请求：逐行产出 `data:` 后面的 JSON 文本。
    static func streamSSE(url: URL, headers: [String: String], body: Data,
                          timeout: TimeInterval = 120) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                var lastError: Error?
                for attempt in 0..<maxAttempts {
                    do {
                        var request = URLRequest(url: url, timeoutInterval: timeout)
                        request.httpMethod = "POST"
                        request.httpBody = body
                        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
                        let (bytes, response) = try await URLSession.shared.bytes(for: request)
                        guard let http = response as? HTTPURLResponse else { throw APIError.emptyResponse }
                        guard (200..<300).contains(http.statusCode) else {
                            var errorData = Data()
                            for try await byte in bytes { errorData.append(byte) }
                            throw APIError.httpStatus(http.statusCode, String(data: errorData, encoding: .utf8) ?? "")
                        }
                        for try await line in bytes.lines {
                            try Task.checkCancellation()
                            guard line.hasPrefix("data:") else { continue }
                            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                            if payload.isEmpty || payload == "[DONE]" { continue }
                            continuation.yield(payload)
                        }
                        continuation.finish()
                        return
                    } catch is CancellationError {
                        continuation.finish(throwing: APIError.cancelled)
                        return
                    } catch {
                        lastError = error
                        if let api = error as? APIError, case .httpStatus(let code, _) = api, (400..<500).contains(code) {
                            break // 4xx 不重试
                        }
                        if attempt < maxAttempts - 1 {
                            try? await Task.sleep(nanoseconds: UInt64(600_000_000 * (attempt + 1)))
                        }
                    }
                }
                continuation.finish(throwing: lastError ?? APIError.network(NSError(domain: "GlassMind", code: -1)))
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// 一次性 JSON 请求（用于测试连接等）。
    static func postJSON(url: URL, headers: [String: String], body: Data,
                         timeout: TimeInterval = 60) async throws -> Data {
        var lastError: Error?
        for attempt in 0..<maxAttempts {
            do {
                var request = URLRequest(url: url, timeoutInterval: timeout)
                request.httpMethod = "POST"
                request.httpBody = body
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw APIError.emptyResponse }
                guard (200..<300).contains(http.statusCode) else {
                    throw APIError.httpStatus(http.statusCode, String(data: data, encoding: .utf8) ?? "")
                }
                return data
            } catch is CancellationError {
                throw APIError.cancelled
            } catch {
                lastError = error
                if let api = error as? APIError, case .httpStatus(let code, _) = api, (400..<500).contains(code) {
                    throw error
                }
                if attempt < maxAttempts - 1 {
                    try? await Task.sleep(nanoseconds: UInt64(600_000_000 * (attempt + 1)))
                }
            }
        }
        throw lastError ?? APIError.network(NSError(domain: "GlassMind", code: -1))
    }
}
