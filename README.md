# GlassMind AI

一款以 Apple 原生 Liquid Glass 为视觉核心的多 AI 圆桌讨论应用。

多个 AI 模型组成圆桌，围绕你的问题独立发言、交叉阅读、多轮辩论，最后由主持人给出结论。这不是多模型同时回答，而是一套真正的 Multi-Agent Debate 系统。

## 功能

- **AI 圆桌会议**：2–8 个 AI 参与者，1–10 轮讨论
  - 第一阶段：每个 AI 独立发表观点（并发调用）
  - 第二阶段：每个 AI 都能读到其他 AI 的观点
  - 第三阶段：相互辩论——支持、反对、找逻辑漏洞、提事实疑问、给替代方案
  - 第四阶段：多轮讨论，每轮都把之前全部发言整理为上下文
  - 第五阶段：主持人总结（共识 / 争议 / 最有说服力的论据 / 被推翻的观点 / 未解决问题 / 综合结论）
  - 用户可以中途加入讨论、暂停 / 继续 / 终止、结束后继续辩论、导出 Markdown
- **模型接入**：OpenAI、Anthropic Claude、Google Gemini、xAI Grok、Mistral、OpenRouter、Groq、DeepSeek、通义千问、Kimi、智谱 GLM、MiniMax、百度千帆、火山豆包、腾讯混元、SiliconFlow、ModelScope
  - 每家供应商独立配置 API Key、Base URL、模型名
  - OpenAI-compatible 协议 + Anthropic / Gemini 独立适配器
  - 流式输出、超时 / 重试 / 取消、明确的错误提示
  - 测试连接
- **角色管理**：自定义 AI 角色的名字、身份、系统提示词、发言风格、绑定模型
- **历史记录**：SwiftData 本地保存，支持搜索、删除、重命名、继续查看、导出
- **Liquid Glass**：全部使用 Apple 原生 `glassEffect`（iOS 26+），低版本自动降级为系统材质；支持浅色 / 深色、动态字体
- **隐私**：API Key 只存本机 Keychain，不写进源码，不上传任何服务器

## 安装（iPhone）

1. 在 [Releases](../../releases) 下载最新的 `GlassMind-iOS-vX.X.X.ipa`
2. 用全能签等自签工具安装到 iPhone（免费签名有效期 7 天）
3. 打开应用，在「模型」页为每个供应商填写 API Key 并测试连接
4. 在「圆桌」页输入问题、选参与者、开始讨论

详细步骤见 [INSTALL.md](INSTALL.md)。

## API 配置

以 DeepSeek 为例：

1. 打开「模型」页，点右上角 `+`
2. 服务商选 DeepSeek，模型填 `deepseek-chat`
3. 粘贴在 [platform.deepseek.com](https://platform.deepseek.com) 申请的 API Key
4. 点「测试连接」，看到「连接成功」即可使用

各家供应商的 Key 申请地址见应用内「模型」页每个服务商下方的说明。

## 源码编译

需要一台 Mac（Xcode 26+，因为 Liquid Glass 的 `glassEffect` 需要 iOS 26 SDK）：

```bash
brew install xcodegen
xcodegen generate
open GlassMind.xcodeproj
```

或直接用 GitHub Actions：推送到 `main` 分支会自动编译并上传未签名 IPA（见 `.github/workflows/build-ipa.yml`）。

## 架构

```
Sources/
  GlassMindApp.swift   入口 + Tab 导航
  Models.swift         供应商 / 角色 / 辩论数据模型
  APIClient.swift      超时、重试、取消、SSE 流式网络层
  Providers.swift      统一协议 AIProvider + 三类适配器
  DebateEngine.swift   圆桌辩论引擎（交叉阅读 + 多轮反驳）
  Stores.swift         SwiftData 历史记录 + 供应商/角色存储
  GlassUI.swift        Liquid Glass 封装 + 共享组件
  Views/               首页 / 圆桌 / 模型 / 角色 / 历史 / 设置
```

`AIProvider` 是统一协议层：每个供应商一个独立 Adapter，新增模型只需加一个 `ProviderKind` 和默认配置。

## 隐私

- API Key 只保存在本机 Keychain，不会写入源码、日志或上传
- 应用直接请求各供应商官方 API，不经过任何中转服务器
- 讨论记录只保存在本机 SwiftData

## 许可证

MIT License，见 [LICENSE](LICENSE)。
