# Contributing

欢迎提交 Issue 和 Pull Request。

## 开发

```bash
brew install xcodegen
xcodegen generate
open GlassMind.xcodeproj
```

- 最低部署版本 iOS 18.0，优先适配 iPhone 13 及更新设备
- UI 全部用 SwiftUI + Apple 原生 Liquid Glass（`glassEffect`，iOS 26+；低版本用系统材质降级）
- 新增供应商：在 `Models.swift` 的 `ProviderKind` 里加一种，配好默认 Base URL 和模型列表；协议不同时在 `Providers.swift` 里加独立 Adapter，不要假设所有供应商都兼容 OpenAI API
- API Key 绝不允许写进源码、日志或测试数据

## 提交前检查

- `xcodegen generate` 后 Release 构建通过
- 新功能有对应的 UI 入口，不是只有效果图
- 涉及网络的功能有超时、重试和明确的错误提示
