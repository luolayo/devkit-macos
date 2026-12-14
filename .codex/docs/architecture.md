# 系统架构与接口边界

## 模块分层与依赖方向

| 目录 | 职责 | 依赖规则 |
| --- | --- | --- |
| `DevKit/App/` | 窗口、侧栏与首页导航、设置界面、独立窗口生命周期与菜单快捷键路由 | 依赖 `DevKit/Shared` 与 `DevKitCore` |
| `DevKit/Shared/` | `ToolSession`、`WorkspaceBridge`、`CodeEditor`、结果展示、面板骨架与 Worker 客户端 | `WorkspaceStyle.swift` 禁止引用 `DevKit/Workspaces/` 或 `DevKit/App/`，确保编辑器测试隔离编译 |
| `DevKit/Workspaces/` | 各领域专属直接操纵工作台、实时预览视图与动效原语 | 仅作用于界面展现；只读实时预览禁止隐式触发 `session.run()` 或创建后台轮询 |
| `DevKit/Tools/` | 独立工具界面（如 `WebSocketWorkspace`）与 App Intents 适配 | 独立维护长连接会话生命周期 |
| `DevKit/Integrations/Spotlight/` | 系统 Spotlight 动作索引、结果卡片与快捷执行适配 | 依赖 `DevKitCore`、`ApplicationLifetime` |
| `Sources/DevKitCore/` | 工具契约、核心算法、注册表、本地化资源加载与 CLI 命令发现 | 无 SwiftUI/AppKit 界面依赖 |
| `Sources/DevKitWorker/` | 通过 stdin/stdout JSON 协议运行工具核心的独立子进程 | 依赖 `DevKitCore` |
| `Sources/DevKitCLI/` | `devkit` 命令行入口与 Worker 进程控制 | 依赖 `DevKitCore` |
| `Vendor/` | 本地 JS 依赖打包源，产物输出到 `Sources/DevKitCore/Resources/` | 运行时不直接从网络拉取 |

`Package.swift` 定义 `DevKitCore`、`DevKitWorker`、`DevKitCLI` 与 `DevKitSession` 测试目标；应用主工程通过 `DevKit.xcodeproj` 管理，并在构建阶段将 Worker 与 CLI 嵌入 `Contents/Helpers`。

## 执行模型与生命周期

- **会话管理**：`ToolSession<T: ToolModule>`（位于 `DevKit/Shared/ToolSession.swift`）以内存状态管理输入、参数、结果版本号（`completedRun` / `current`）、运行态与错误；仅由用户显式触发执行，禁止通过后台定时器自动轮询结果。
- **输入失效与并发安全**：修改输入或参数会使既有结果标记为非最新（`current = false`）；异步任务返回前校验请求代数，过期响应不能覆盖新状态。
- **独立进程隔离**：常规文本与计算通过 stdin JSON 发送至嵌入式 Worker；原生文件校验使用后台流式摘要读取并支持取消。Worker 设有时限，并在父进程结束或收到终止信号时清理。
- **无窗口任务生命周期**：Spotlight 无窗口任务通过 `ApplicationLifetime` 记录短期活动计数，任务完成后按短空闲阈值自动退出，不启动主应用更新器或常驻后台服务。
- **大文本分页**：超出阈值的大文本在 `CodeEditor` 中按纯文本分段浏览与编辑（保留全文字节用于实际执行、复制与导出），切换分页时释放旧段布局与撤销缓存。
- **CLI 协议**：`devkit list`、`describe` 与 `run` 复用 `ToolRegistry` 与 `OptionField` 元数据；`--format text` 保留原始输出，`--format json` 输出带 `protocolVersion` 的结构化负载。
