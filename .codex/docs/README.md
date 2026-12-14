# DevKit 项目文档

开发约束与项目知识集中维护在本目录。根目录 [AGENTS.md](../../AGENTS.md) 定义统一工程与发布约定，Claude Code 通过 [.claude/CLAUDE.md](../../.claude/CLAUDE.md) 导入。

| 主题 | 文档 | 说明 |
| --- | --- | --- |
| 架构与接口 | [architecture.md](architecture.md) | 目录职责、依赖方向、会话与 Worker 执行边界、CLI 与 Spotlight 契约 |
| 界面与性能规范 | [ui-design.md](ui-design.md) | 原生无框工作台视觉系统、直接操纵规范、滚动性能与无障碍要求 |
| 工具参考 | [tool-reference.md](tool-reference.md) | 9 类、48 个注册工具的 ID、源码位置与能力边界 |
| 开发、多语言与发布 | [development.md](development.md) | Xcode 构建与签名、本地化流程、文档站与完整测试命令 |

面向用户的说明位于 [README.md](../../README.md) 与 [docs/README.md](../../docs/README.md)。文档仅描述当前架构与接口契约，不包含日期、版本号或调试记录。
