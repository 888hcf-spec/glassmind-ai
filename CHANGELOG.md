# Changelog

## v1.0.0 — 2026-12-05

首个正式版本。

- AI 圆桌会议：2–8 个参与者，1–10 轮讨论，独立观点 → 交叉阅读 → 多轮辩论 → 主持人总结
- 模型接入：17 家国内外供应商，OpenAI-compatible + Anthropic / Gemini 独立适配器，流式输出
- API Key 本机 Keychain 保存，支持测试连接、自定义 Base URL 和模型名
- 角色管理：自定义名字、身份、系统提示词、发言风格、绑定模型
- 历史记录：SwiftData 本地保存，搜索、删除、重命名、导出 Markdown
- Liquid Glass：Apple 原生 `glassEffect`（iOS 26+），低版本自动降级
- 设置：主题、Liquid Glass 开关、语言、隐私清理、关于

### 已知问题

- 附件（图片 / 文件）暂不支持发送给模型
- 辩论中途暂停只在当前发言结束后生效
- 模型用量只在供应商返回用量数据时统计
- 未在真机上做过完整的多模型实测；请用自己的 API Key 验证
