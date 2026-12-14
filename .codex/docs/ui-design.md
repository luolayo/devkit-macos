# 原生界面与性能规范

## 桌面工作台视觉原则

- **原生层级与色彩**：主窗口基于 `NavigationSplitView` 与系统工具栏；窗口基底使用 `NSColor.workspaceBase`，内容面板使用 `workspaceCard` 与 `workspaceSubtleSurface`，辅以 1px 细边框与色调分层表达层级。
- **去重与去框化**：窗体标题栏已承担工具名显示，内容区禁止再堆叠额外的标题介绍横幅。控件直接嵌入工作区顶部轻量命令条（`StudioCommandStrip`）或参数栏中。
- **直接操纵与实时可视化**：
  - 数值、进制、单位换算、CSS 单位与数字格式采用 `StudioHeroInputField`（无边框大字号等宽输入 + 焦点细下划线），并在右侧同步渲染多格式可点击结果卡片。
  - 颜色与 WCAG 对比度直接在实时画布上内联编辑与拾色；Cron 提供五字段交互式可视构造器；生成器采用结果优先视图与熵强度指示。
  - JSON 工作台内建原生折叠树、表格视图（支持单元格点击复制与行列统计）和代码视图。
  - 编辑器采用共享原生 `CodeEditor`，实时预览严格保持纯计算只读，不产生副作用。

## 渲染与滚动性能约束

- **禁止实时模糊阴影动画**：滚动卡片容器、网格卡片（`HomeToolCard`）和面板修饰器（`FloatingPane`、`FlushWorkbenchRibbon`、`FloatingSidebarPanel`）禁止挂载动态 `.shadow(...)` 模糊投影。
- **禁止网格与长列表的整行悬停重绘**：`HomeToolCard` 与高密度列表行不触发行级缩放或容器级弹簧重算；行内辅助操作（如复制按钮）的悬停状态隔离在最小子视图（如 `InlineCopyIconButton`）内。
- **昂贵计算缓存**：JSON 解析与扁平可见树列表（`JsonParsedSummary` / `cachedFlatNodes`）、字符构成统计等在数据源变化时计算一次并缓存，禁止在 `body` 每次重绘中重复解析；棋盘格画布（`CheckerboardBackground`）使用缓存的平铺 `NSImage`。
- **单次求值**：条件分支中的 `livePreviewContent` 在单次渲染周期内只构建与判空一次。
- **侧栏定位稳定**：侧栏手动点击选择行时设置标记抑制意外滚动，仅程序跳转定位时揭示目标条目。

## 辅助功能与动效

- **动画开关**：所有通过 `StudioMotion` 发起的过渡、滑动胶囊（`SlidingPillBar`）与数值/图标动效都检查 `@Environment(\.accessibilityReduceMotion)`，开启减少动态效果时退化为零动画切换。
- **高对比与透明度**：尊重 `accessibilityReduceTransparency` 与 `colorSchemeContrast` 语义边界，选中态不仅依靠颜色区分。
- **多窗口与快捷键**：独立输入/结果/对照窗口共享业务 `ToolSession` 但独立维护展现状态；快捷键按当前焦点窗口路由，`⌘↩︎` 执行或取消、`⌘⇧C` 复制完整当前结果。
