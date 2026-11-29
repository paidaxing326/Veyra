# 决策记录（Architecture Decision Records）

> 记录 Veyra 在**范围、架构、交互**上的关键决策：为什么这样选、放弃了什么、什么时候可以重开。
> 新决策按 `ADR-NNN` 追加，不要改写历史条目；推翻旧决策时新增一条并在旧条目标注「已被 ADR-XXX 取代」。

| 字段 | 说明 |
|---|---|
| 状态 | 已采纳 / 已取代 / 提案中 |
| 日期 | 决策日期 |
| 背景 | 当时的问题与约束 |
| 决策 | 选了什么 |
| 备选 | 放弃的方案与原因 |
| 影响 | 带来的约束与后续动作 |

---

## ADR-001 备份采用单文件 `.veyra` JSON

- **状态**：已采纳（2026-11-29）
- **背景**：M1.6-A 需要可逆的本地备份。早期方案是 ZIP 容器（manifest.json + data.json + attachments/）+ 重启换 store。
- **决策**：单文件 `.veyra`，内容是 UTF-8 JSON envelope：`format/formatVersion/schemaVersion/appVersion/createdAt/counts/dataSHA256/data`；`dataSHA256` 是对 `data` 规范化 JSON 的 SHA-256。
- **备选**：ZIP + manifest + 重启换 store —— App Sandbox 下打包与启动期替换 store 风险高；TickTick 的备份本身也只导出任务数据。
- **影响**：附件只备份**元数据**（二进制打包推迟到 V1.1）；恢复走**就地事务** + pre-restore 快照，不需要重启。

## ADR-002 折叠侧栏只收清单树，模块导轨常驻

- **状态**：已采纳（2026-11-29）
- **背景**：TickTick 隐藏侧栏后导轨仍在；Veyra 原本把导轨放在 sidebar column 内，系统 toggle 会连导轨一起隐藏。
- **决策**：`listCollapsed` 只折叠 `SidebarView`；侧栏列宽在折叠时收缩到 `SidebarRailView.width`（58pt）；移除系统 `.sidebarToggle` 与「帮助」菜单里的 `toggleSidebar:`，改用自定义命令（⌘⇧S）。
- **备选**：保留系统 toggle 并在 `columnVisibility` 变化时强行拉回 —— 与框架对抗，状态机脆弱。
- **影响**：导轨永不清失；需要维护一份自定义命令与 toolbar item。

## ADR-003 导轨 tooltip 画在 split view 的 overlay 上

- **状态**：已采纳（2026-11-29）
- **背景**：tooltip 在 58pt 导轨内部会被侧栏选中行遮挡；折叠成 58pt 后又被 `clipsToBounds` 容器裁掉。
- **决策**：通过 `RailHoverKey` preference 把图标 frame 上报，在 `NavigationSplitView` 的 `.overlay` 上绘制，并用 `GeometryReader` 把锚点换算到 overlay 本地空间（修正 titlebar safe area 偏移）。
- **备选**：`zIndex` 抬升 —— 只能盖住背景，盖不住 `List` 选中行；窗口级 NSPanel —— 过重。
- **影响**：tooltip 永远在侧栏之上且不被裁剪；坐标换算依赖 overlay 的 safe area 行为，需在布局变化时回归。

## ADR-004 导入导出的格式契约

- **状态**：已采纳（2026-11-29）
- **背景**：TickTick 支持 CSV / iCal / Markdown 导出与导入，需要可被外部应用消费的稳定契约。
- **决策**：CSV 固定 16 列（`id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at`）、LF、UTF-8 BOM、RFC 4180；iCal 有日期用 `VEVENT`、无日期用 `VTODO`，RRULE 支持 `FREQ/INTERVAL/BYDAY/BYMONTHDAY/COUNT/UNTIL`，75 octet 折行；Markdown 使用 `# 清单` / `## 分组` / `- [ ]` / `[高]` / `📅` / `✅`。
- **备选**：与 TickTick 逐字节对齐 —— 其导出格式未公开且版本漂移，选择「字段等价 + 可解析」而非字节等价。
- **影响**：导入必须按同一契约解析；往返保真以字段为单位（≥95%），不承诺字节一致。

## ADR-005 重复规则增加「每月第 N 个星期 X」

- **状态**：已采纳（2026-11-29）
- **背景**：TickTick 支持「每月第二个周二」，原 `RecurrenceRule` 只有 `monthDays`。
- **决策**：新增 `monthlyWeekday`（1…7）与 `monthlyWeekdayOrdinal`（1…5，-1 表示最后一个），仅 `.monthly` 且 `monthDays.isEmpty` 时生效；两者同时存在时 `monthDays` 优先。
- **备选**：扩展 `monthDays` 语义 —— 会破坏既有数据与 UI。
- **影响**：旧 JSON 自动解码为 nil，无需迁移；iCal 输出 `BYDAY=2TU` / `BYDAY=-1TU`。

## ADR-006 任务详情菜单由模型驱动

- **状态**：已采纳（2026-11-29）
- **背景**：TickTick 的 `…` 菜单条目多、顺序敏感、随状态变化（完成/放弃/回收站），手写 `switch` 难以测试。
- **决策**：`TaskDetailMenuModel.entries(for:model:)` 返回含分隔线与 `isEnabled` 的条目数组，视图逐条渲染；测试直接断言顺序与启用性。
- **备选**：在 View 里手写 `Menu { ... }` —— 顺序与禁用态无法单测。
- **影响**：新增菜单项必须同时更新模型与顺序断言（这是需求变更，不是放宽测试）。

## ADR-007 打印使用 TextKit 分页与固定颜色

- **状态**：已采纳（2026-11-29）
- **背景**：`labelColor` 等动态色在深色模式会解析成白色，打印出空白页；`draw(_:)` 忽略 `dirtyRect` 会导致多页重复。
- **决策**：`TaskPrintPaginator` 用 TextKit（每页一个 `NSTextContainer`）计算字符区间；打印视图实现 `knowsPageRange` / `rectForPage`，按 `currentPage` 只画该页；打印统一用固定颜色。
- **备选**：`NSTextView` 直接打印 —— 分页与页眉页脚控制不足。
- **影响**：列表打印与单任务打印共用分页器；深色模式打印可读。

## ADR-008 URL Scheme 用 Info.plist 生成 + 单一 handler

- **状态**：已采纳（2026-11-29）
- **背景**：`INFOPLIST_KEY_*` 无法表达 `CFBundleURLTypes`（数组），Xcode 会静默丢弃。
- **决策**：`project.yml` 改用 xcodegen 的 `info:` 生成 `Veyra/Info.plist`，注册 `veyra` scheme；`VeyraApp` 用 `.onOpenURL` 交给 `AppModel.handle(url:)` 单一入口解析与校验。
- **备选**：手工维护 `Info.plist` 与 `GENERATE_INFOPLIST_FILE` —— 两套来源易漂移。
- **影响**：`make generate` 必须保持幂等；非法 URL 一律拒绝且不创建半条数据。

## ADR-009 Clean-room 政策

- **状态**：已采纳（2026-11-28）
- **背景**：目标是行为与 UI/UX 对齐，但不能复制第三方代码或资产。
- **决策**：只描述**行为、布局、交互与格式兼容性**；禁止粘贴代码、图标、文案、资产名；逆向仅用于理解数据模型与行为边界。
- **备选**：直接复刻资源 —— 法律与伦理风险，且与项目原则冲突。
- **影响**：所有实现为原创；发布前做 Clean-room 抽查（见 `engineering/CLEAN_ROOM_AUDIT.md`）。

## ADR-010 设置项统一走 `@AppStorage("veyra.settings.*")`

- **状态**：已采纳（2026-11-29）
- **背景**：设置需要「即时保存 + 可恢复默认 + 可被视图订阅重绘」。
- **决策**：所有设置 key 以 `veyra.settings.` 前缀集中管理；视图用 `@AppStorage` 订阅；「恢复默认」只重置该前缀，不动用户数据。
- **备选**：独立 Settings 模型 + 手动通知 —— 样板代码多，易漏刷新。
- **影响**：新增设置必须登记到 `M17_SETTINGS.md`（key、默认值、影响范围）。
