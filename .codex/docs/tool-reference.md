# 工具目录与能力边界

应用注册 9 个分类共 48 个工具入口，权威注册表位于 [ToolRegistry.swift](../../Sources/DevKitCore/Registry/ToolRegistry.swift)。所有工具共享同一核心引擎（Native App / CLI / Spotlight）。

## 编码与转换

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `base64` | Base64 | 标准与 URL Safe UTF-8 编解码；实时预览与字节对比；非 UTF-8 明确拒绝 |
| `url-codec` | URL 编解码 | Component、完整 URL 与表单模式（空格与 `+` 显式区分）；解码要求 UTF-8 |
| `data-url` | Data URL | 图片编码为 Data URL 及还原预览导出；文本 Data URL 上限 5 MiB，拒绝非图片载荷 |

## 结构化数据

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `json` | JSON 工作台 | 格式化、压缩、校验、路径列表、JSONPath/Pointer 查询、结构对比、JSON Schema 校验、TypeScript 类型生成；内建树视图与表格视图 |

## 摘要与令牌

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `hash` | 哈希摘要 | MD5 / SHA-1 / SHA-256 / SHA-512；实时四算法对比与分组显示；旧算法标记兼容用途 |
| `hmac` | HMAC | SHA-256 / SHA-512；支持 UTF-8 / Hex / Base64 密钥与 Hex / Base64 输出 |
| `file-checksum` | 文件校验 | 原生后台流式读取文件计算摘要与比对，支持进度与取消 |
| `jwt` | JWT 工作台 | Header / Payload / Signature 三段彩色识别与实时解码；可选 HS256 验签；`exp`/`nbf` 相对时间与状态校验 |
| `pem-certificate` | PEM 与证书 | 解析首张 PEM/DER X.509 证书主体、有效期与 SHA-256；不校验信任链或私钥 |

## 标识与测试数据生成

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `uuid` | UUID | RFC 9562 v4 / v7 批量生成与单条点击复制；v7 同毫秒不保证单调递增 |
| `ulid` | ULID | 26 位 Crockford Base32 标识生成与时间戳解析 |
| `nanoid` | Nano ID | 安全随机与自定义字符集，带熵强度指示；总字符上限 100,000 |
| `random-string` | 随机字符串 | 无偏安全随机采样，支持排除易混字符 |
| `mock-data` | Mock 数据 | 基于模板与可重复种子的 JSON / CSV 模拟数据；仅用于测试 |
| `qr-code` | 二维码 | Core Image 生成 PNG（可调纠错级别与缩放）及 Vision 图片识别；上限 2000 UTF-8 字节 |

## 文本与匹配

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `text-diff` | 文本对比 | 逐行增删差异高亮，支持忽略行首尾空白；上限 10,000 行 |
| `text-case` | 命名与大小写 | camel / Pascal / snake / kebab / UPPER / lower 实时六联卡片互转与单点复制 |
| `text-lines` | 文本行处理 | 去重、排序、逆序、去空行、行号与前后缀批处理 |
| `text-stats` | 文本统计 | 字素、码点、UTF-16、UTF-8 字节、行数、词数仪表盘与字符构成占比条 |
| `regex` | 正则测试 | ECMAScript 标志（`g`/`i`/`m`/`s`/`u`）、内联高亮匹配片段、捕获组芯片与替换预览 |
| `text-replace` | 文本查找替换 | 普通文本或正则批量查找替换及实时命中计数 |
| `markdown` | Markdown | 安全白名单 HTML 渲染；禁止外部脚本与远程资源加载 |

## 时间与数值

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `timestamp` | 时间戳 | 秒/毫秒与日期互转、当前时钟快照、多时区与相对时间实时卡片 |
| `date-time` | 日期与时区 | 源/目标时区转换（支持搜索与互换）、日历加减与时间差计算 |
| `cron` | Cron | 五字段可视构造器与快速预设、时区与起算点后多次触发时间预览；不创建系统任务 |
| `number-base` | 进制转换 | 二 / 八 / 十 / 十六进制精确 BigInt 转换及 4-bit 分组实时卡片 |
| `number-format` | 数字格式 | Decimal 38 位有效数字，四类舍入模式并排对比与千分位分隔 |
| `unit-convert` | 单位转换 | 数据大小（SI/IEC）、时长与传输速率同组全单位同步换算 |

## Web 与网络

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `url-parser` | URL 解析 | 地址栏式输入，分解 Scheme / Host / Port / Path / Query 参数卡片与 Fragment |
| `query-string` | 查询参数 | 有序键值对 JSON 互转，保留重复键与空值语义 |
| `http-status` | HTTP 状态码 | 按 1xx–5xx 分类检索，展示标准状态短语与语义说明 |
| `mime-types` | MIME 类型 | 基于系统 UTType 映射扩展名与 MIME 类型 |
| `cookie` | Cookie | Cookie 请求头与多行 `Set-Cookie` 响应头有序解析 |
| `curl-convert` | cURL 转换 | 静态解析常用 cURL 参数为 fetch / 结构化 JSON；拒绝 Shell 表达式与 `@文件` |
| `http-client` | HTTP 调试 | 手动请求 HTTP/HTTPS，键值请求头与正文切换，响应状态条与 5 MiB 上限 |
| `websocket` | WebSocket 调试 | 专属长连接面板（支持 `ws://` / `wss://`、消息双向记录、单条复制与 5 MiB 限制） |
| `dns` | DNS 查询 | 基于系统 `dig` 手动查询 8 类记录，支持可选自定义解析器与端口；3 秒超时 |

## 前端样式

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `color` | 颜色转换 | sRGB / HEX / RGB / HSL / 透明度实时画布内联编辑、通道滑块与深浅色预览 |
| `contrast` | 颜色对比度 | WCAG 2.2 实时比值条与 Normal/Large AA/AAA 2×2 评分矩阵 |
| `css-unit` | CSS 单位 | `px` / `rem` / `em` / `vw` / `vh` 像素标尺与全单位实时换算卡片 |

## 代码与图形资源

| ID | 工具 | 核心能力与边界 |
| --- | --- | --- |
| `code-format` | 代码格式化 | Prettier（JS / TS / HTML / CSS）与多方言 SQL 格式化；可调缩进与 Dialect |
| `code-minify` | 代码压缩 | Terser / CSSO / parse5 本地安全压缩；不执行输入脚本 |
| `svg` | SVG 工作台 | SVGO 优化与网格/浅/深三种画布安全预览；禁止脚本与外部引用 |
| `image-convert` | 图片格式转换 | PNG / JPEG / HEIC 互转（取首帧并保留文件体积对比） |
| `image-resize` | 图片尺寸 | 等比边界缩放、透明画布居中或裁剪填充，输出 PNG |
| `image-compress` | 图片压缩 | 有损 JPEG 质量调节与目标体积压测 |
| `image-metadata` | 图片信息 | 查看 EXIF/图片属性或重编码剥离元数据 |
| `favicon` | 网站图标 | 生成多尺寸 PNG 集与 `.ico`，支持分项切换预览与目录批量导出 |
