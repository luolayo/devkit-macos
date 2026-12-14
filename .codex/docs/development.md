# 开发、本地化与发布维护

## Xcode 构建与发布约定

严格遵循根目录 [AGENTS.md](../../AGENTS.md)：

- **日常开发与验收**：在 Xcode 中打开 `DevKit.xcodeproj`，选择 `DevKit` scheme 与 `My Mac`，使用 `⌘R` 运行调试。Debug 产物为 `DevKit Debug.app`（`app.devkit.macos.debug`），Release 为 `DevKit.app`（`app.devkit.macos`），两者拥有独立的偏好设置与 Spotlight 索引。
- **签名与配置**：签名团队维护在 Xcode Signing & Capabilities 与本机忽略文件 `Config/Signing.local.xcconfig` 中；不得修改他人的签名配置或向共享 `project.yml` / `project.pbxproj` 写入本机团队 ID。
- **工程结构同步**：新增或移除 Swift 源码文件时，在确认工作区干净后执行 `xcodegen generate`，随即将意外变更的 `.xcscheme` 从 `HEAD` 恢复，并清理生成时附带的默认 `DEVELOPMENT_TEAM` 字段。
- **打包分发**：使用 Xcode `Product → Archive` 与 Organizer `Distribute App` 完成签名、公证和导出；仅当明确要求正式发布时再上传附件与更新 Feed。应用内更新采用 Sparkle，公私钥通过钥匙串 `app.devkit.macos` 账户管理，不向仓库提交私钥。

## 多语言与资源维护

- **单一翻译来源**：`Sources/DevKitCore/Resources/Translations/en.json` 为英文基准键目录，`zh-Hans.json` 及新增语言目录按相同英文字典序键维护；占位符使用 `{0}`、`{1}`，不修改用户数据或算法关键词。
- **实时语言切换**：通过 `LanguageSelection` + Observation 自动刷新文本；禁止在容器视图中使用 `.id(language)` 重建编辑会话。
- **校验与同步**：修改 Swift / JS 文案或 JSON 目录后执行同步与校验：

```sh
uv run python3 Scripts/localization.py
uv run python3 Scripts/localization.py --check
```

## JavaScript 离线引擎

- `Vendor/` 包含格式化与压缩离线引擎构建脚本；常规 Swift 构建不依赖 Node.js。修改引擎逻辑时运行：

```sh
npm ci --prefix Vendor --ignore-scripts
node Vendor/build.mjs
```

- 新增 `ToolModule` 实现后运行 `uv run python3 Scripts/update-registry.py` 刷新显式注册表。

## 文档站与说明整理

- 面向用户的中英文文档位于 `docs/`（中文）与 `docs/en/`（英文），通过 `docs/.vitepress/tool-catalog.json` 共享工具目录元数据。
- 验证文档站双语对应、工具参数一致性与构建产物：

```sh
npm test --prefix docs
npm run build --prefix docs
```

## 完整测试与验证命令

```sh
xcodebuild -project DevKit.xcodeproj -scheme DevKit -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
uv run python3 Scripts/localization.py --check
zsh Scripts/test-appearance.sh
zsh Scripts/test-editor.sh
DEVKIT_LANGUAGE=zh-Hans zsh Scripts/test-menu-localization.sh
DEVKIT_LANGUAGE=zh-Hans swift test --filter DevKitSessionTests
DEVKIT_LANGUAGE=en swift test --filter LocalizationTests
```

检查打包后的 CLI 与 Spotlight 元数据时，传入 Xcode 实际产物路径：

```sh
DEVKIT_LANGUAGE=zh-Hans uv run python3 Scripts/integration-tests.py "/path/to/DevKit Debug.app"
uv run python3 Scripts/check-spotlight-metadata.py "/path/to/DevKit Debug.app"
```
