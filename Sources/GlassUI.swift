import SwiftUI

// MARK: - Liquid Glass (原生 API，iOS 26+；低版本降级为系统材质）

extension View {
    /// Liquid Glass 开关：用户在设置里关闭后降级为普通材质。
    private var glassEnabled: Bool {
        UserDefaults.standard.object(forKey: "glassmind.glassEnabled") as? Bool ?? true
    }

    @ViewBuilder
    func liquidGlass(cornerRadius: CGFloat = 20) -> some View {
        if !glassEnabled {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    @ViewBuilder
    func liquidGlassTinted(_ tint: Color, cornerRadius: CGFloat = 20) -> some View {
        if !glassEnabled {
            self.background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(tint.opacity(0.35)), in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    @ViewBuilder
    func liquidGlassCapsule() -> some View {
        if !glassEnabled {
            self.background(.ultraThinMaterial, in: Capsule())
        } else if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .capsule)
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Shared components

struct GlassCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlass(cornerRadius: 24)
    }
}

struct AgentAvatar: View {
    let role: AgentRole
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: role.colorHex).opacity(0.18))
                .frame(width: size, height: size)
            Image(systemName: role.symbol)
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(Color(hex: role.colorHex))
        }
    }
}

struct UsageBadge: View {
    let usage: Usage?

    var body: some View {
        if let usage, usage.totalTokens > 0 {
            Text("\(usage.totalTokens) tokens")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .liquidGlassCapsule()
        }
    }
}

/// 简易 Markdown 渲染：支持 ``` 代码块，其余用系统 Markdown 文本渲染。
struct RichTextView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let body):
                    if let attributed = try? AttributedString(markdown: body) {
                        Text(attributed)
                            .font(.body)
                            .textSelection(.enabled)
                    } else {
                        Text(body).font(.body).textSelection(.enabled)
                    }
                case .code(let body):
                    Text(body)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private enum Segment {
        case text(String)
        case code(String)
    }

    private var segments: [Segment] {
        var result: [Segment] = []
        var rest = text
        while let start = rest.range(of: "```") {
            let before = String(rest[..<start.lowerBound])
            if !before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                result.append(.text(before))
            }
            rest = String(rest[start.upperBound...])
            if let end = rest.range(of: "```") {
                var code = String(rest[..<end.lowerBound])
                if let newline = code.firstIndex(of: "\n") {
                    code = String(code[code.index(after: newline)...])
                }
                result.append(.code(code))
                rest = String(rest[end.upperBound...])
            } else {
                result.append(.code(rest))
                rest = ""
            }
        }
        if !rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.append(.text(rest))
        }
        return result
    }
}

struct StatusDot: View {
    enum State { case ok, missing, error }
    let state: State

    var body: some View {
        Circle()
            .fill(state == .ok ? Color.green : state == .missing ? Color.gray : Color.red)
            .frame(width: 8, height: 8)
    }
}
