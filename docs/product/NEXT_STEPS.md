# Veyra — Next Steps

> 更新：2026-11-29（第四轮）
> 基线：`main` `3c22cce`（M1.5 全部 + M1.6-A/B1/B2/C 已合并）
> 测试：**1,312 tests / 0 failures**（1266 全量 + 46 条 M1.6-C 用例）
> 当前状态：M1.6 全部收官；**M1.7-A 设置九分页验收中**

---

## 0. 当前状态（一句话）

Veyra 已经是一个**可日常使用的本地优先 Mac 任务管理器**：任务/清单/标签/子任务/重复/提醒/日历/看板/过滤器/四象限/习惯/专注/倒数日/笔记/模板/附件/文件夹/分组全部落地，双语、深色、键盘路径与设计系统成型。M1.6 已把**数据带得走、带得回**（备份/恢复/导出）并补齐**导入、分享、打印、URL Scheme**；当前进入 M1.7 的交付打磨（设置、无障碍、引导、性能）。

---

## 1. 已完成

### 1.1 M1.3 — 数据地基 + 视图/模块对齐

- **Schema v3**：`TaskItem`、`ProjectItem`、`TagItem`、`TaskTag`、`ChecklistItem`、`ProjectGroup`、`SectionItem`、`FilterItem`、`RepeatException`、`NoteItem`、`TemplateItem`、`AttachmentItem`、`HabitItem`、`HabitCheckinItem`、`FocusSessionItem`、`CountdownItem`、`StickyItem`、`MatrixProfile`、`MatrixQuadrant`、`ActivityItem`。
- **任务语义**：完成 / 重开 / Won't Do / 软删除 / 垃圾桶 / 恢复 / 永久删除 / 30 天自动清理。
- **撤销/重做**：任务增删改、完成、移动、分组移动、删除；批量操作合并为单条撤销。
- **提醒**：多重提醒偏移、全天 09:00、完成/删除/放弃取消、异步竞态防护。
- **重复**：日/周/月/年、间隔、weekday/monthDay、count/until、repeatFrom、月末/闰年、例外（跳过/覆盖/拆分系列）、系列 ID。
- **过滤器**：递归 AST（all/any/not）、10 字段 × 13 匹配器、嵌套条件组（最多 3 层）、实时预览、名称唯一。
- **视图**：列表 / 看板 / 日历（年/月/周/多周/3 日/日/议程）、拖拽改期、当前时间线、清单勾选。
- **模块**：四象限（多 profile、拖拽、自动归类）、摘要 / 每周回顾、习惯（打卡/跳过/热力图/提醒）、专注（番茄/正计时/倒计时/菜单栏）、倒数日。
- **UI/UX 对齐**：M1.3-C 通过核心/次级门槛；后续轮次持续打磨。

### 1.2 M1.4 — 笔记 / 模板 / 附件 / 文件夹 / 分组

- **笔记**：Markdown 编辑器 + 预览、标题/正文/清单/标签/置顶、搜索、全部/已置顶/垃圾桶、软删除/恢复/永久删除、空草稿不落库、任务→笔记转换。
- **模板**：CRUD、名称唯一、应用（标题/备注/检查项/标签/优先级/清单/到期偏移）、从任务保存为模板、复制、垃圾桶；应用后撤销一并移除检查项。
- **附件**：复制进容器、相对路径、重名拒绝/放行、软删除/恢复/撤销、永久删除释放文件、缺失文件提示、链接附件、路径穿越防护、孤儿清理。
- **文件夹**：创建/重命名/解散、清单移入移出、折叠持久化、解散不删任务、归档保留归属。
- **分组**：列表视图 Section 分组标题（可折叠/拖拽/右键“移动到分组”）、看板列（排序/重命名/删除/拖拽卡片）、同一实体。
- **任务详情**：`…` 菜单补齐“存为模板…/转为笔记/管理模板…”。
- **导航**：笔记从导轨移到侧栏“智能清单”行；模板不再占导轨，从任务详情进入。
- **测试**：1000 tests / 0 failures。

### 1.3 M1.5 — UI Polish

- **四栏构图**：导轨 / 侧栏 / 列表 / 详情，列表与详情之间加分隔线；折叠侧栏只收清单树、保留导轨。
- **导轨 hover**：深色 tooltip + 模块名；tooltip 绘制在 sidebar 容器层之上，不被选中行遮挡。
- **导轨对齐**：主图标贴顶、垃圾桶/设置贴底（各 10pt）；组间唯一弹性空间。
- **测试**：1004 → **1007 tests / 0 failures**；第 5 轮 PASS 后合并。
- **最新 UI/UX 基线（M1.5 第 5 轮）**：侧边栏/导轨 87.5%、任务列表 88.5%、任务详情 88.0%、日历 85.5%、看板 89.0%、四象限 84.5%、笔记 80.0%、模板 80.0%、附件 83.0%、文件夹 86.0%。

### 1.4 M1.6-A — 导入导出与备份（已合并）

- **JSON 备份/恢复**：单文件 `.veyra`（`format/formatVersion/schemaVersion/appVersion/createdAt/counts/dataSHA256/data`）；SHA-256 校验；dry-run；替换/合并/跳过重复三种策略（merge 按 `modifiedAt` 新者胜 + tombstone）；恢复前自动快照（保留 3 份/30 天）；单事务 + 失败回滚；旧备份（round-1 键名）兼容。
- **导出**：Markdown / CSV（16 列、LF、BOM）/ iCal（VEVENT+VTODO、RRULE 含 `BYDAY=2TU`、EXDATE、VALARM、TZID、75 octet 折行）/ TXT；格式选择、范围（全部/清单/过滤器/任务）、5 个选项开关、前 20 行预览、进度与取消、Finder 定位。
- **重复引擎**：新增「每月第 N 个星期 X」（`monthlyWeekday` / `monthlyWeekdayOrdinal`），与「按月日」互斥。
- **测试**：新增 71 条；全量 1083 / 0；UI/UX 83.4%。

### 1.5 M1.6-C — 任务详情动作菜单（已合并）

- `…` 菜单按 TickTick 顺序对齐：添加子任务 / 标签 / 上传附件 / 开始专注 ‖ 完成 / 置顶 / 放弃 ‖ 存为模板 / 转为笔记 / 创建副本 / 复制链接 / 管理模板 / 移动到 ‖ 导出 / 打印 ‖ 删除。
- **复制链接**：`veyra://task/<uuid>` 写入剪贴板。
- **打印**：TextKit 分页（`TaskPrintPaginator` + `knowsPageRange`/`rectForPage`）。
- **附件右键**：Quick Look / 重命名（只改显示名）/ 在 Finder 中显示 / 存储副本。
- **测试**：新增 46 条；全量 1129 / 0；UI/UX 85.0%。

---

## 2. 进行中：M1.6-B — 导入 / 分享 / 打印 / URL Scheme

> 规格见 **`docs/sprints/SPRINT_M16.md`**（唯一依据，v1.2）。
> M1.6-B 拆为 **B1 导入** 与 **B2 分享/打印/URL**，可并行。

### 2.1 范围

| 交付 | Workstream | 内容 | 覆盖 |
|---|---|---|---|
| **B1** | C | CSV 导入：编码/分隔符/字段映射/冲突/错误行/快照回滚 | REQ-DAT-005 |
| **B1** | C | iCal 导入：VEVENT/RRULE/EXDATE/VALARM | REQ-DAT-005 |
| **B2** | D | 分享任务：文本 + 1080×1350 图片卡片 + 系统分享面板 | IMP-11 |
| **B2** | D | 打印列表：仅标题 / 标题+内容、范围、页眉页脚页码、10k 分页 | IMP-05/06 |
| **B2** | D | URL Scheme：`veyra://add`、`veyra://task/<uuid>`、`CFBundleURLTypes` | URL Scheme |
| **B1/B2** | E | 设置→数据、导入向导、分享/打印 sheet、双语、VoiceOver、性能 | 横切 |

### 2.2 退出标准（M1.6-B 摘要）

- **B1**：AC-IM-01…14、AC-UI-07 的 P0/P1 通过；AC-PERF-04…05（P2）有记录；CSV/iCal 往返保真 ≥95%；不支持 RRULE 100% 降级。
- **B2**：AC-SH-01…10、AC-PR-01…10、AC-URL-01…10、AC-UI-08 的 P0/P1 通过；AC-PERF-06（P2）有记录。
- 分享文本/图片生成成功率 100%；打印分页不跨行/不跨块 100%；URL 合法/非法处理 100%。
- 全量 `1129 + 新增`，0 failures；与 TickTick 任务详情 `…` 菜单相似度 ≥80%。

### 2.3 当前状态（M1.6-B）

- [x] `docs/sprints/SPRINT_M16.md` 已补齐 B1/B2 规格（§4.3、§4.3A/B/C）。
- [ ] B1 Coding：进行中。
- [ ] B2 Coding：进行中（URL handler → 分享 → 列表打印）。
- [ ] Testing：B1/B2 提交 PR 后分别验收。

---

## 3. 后续：M1.7 — 设置 / 无障碍 / 引导 / 性能

> 目标：把“能用”变成“好用、可交付”。

### 3.1 设置页（REQ-SET-001…005）

- 九个分页：**通用、外观、通知、快捷键、日历、专注、习惯、数据、关于**。
- 数据页在 M1.6 已完成；M1.7 补齐其余分页与默认值/重置/关于/功能开关。
- 功能开关：习惯 / 专注 / 倒数日 / 四象限 / 便签可禁用；任务/日历不可禁用。
- 设置即时保存（语言除外，需重启提示）；损坏设置可自愈。

### 3.2 无障碍（REQ-UX-004 / NFR-008）

- VoiceOver：所有按钮/行/卡片有 label；焦点顺序合理；进度/错误/完成有通知。
- 键盘：全流程可完成；焦点环可见；无键盘陷阱。
- Reduce Motion：动效降级；尊重系统设置。

### 3.3 引导（REQ-UX-005）

- 首次运行：欢迎、3–4 页轮播（捕获/组织/计划/回顾）、创建第一个任务。
- 空状态：9 个空状态 + 12 个错误态文案矩阵（中英）。
- 可跳过；可从帮助菜单重新打开。

### 3.4 性能（NFR）

- 10k 任务冷启动 <1.5s；搜索/筛选/排序 <200ms；强制退出 20 次零丢失。
- M1.6 预算：备份 ≤5s、恢复 ≤10s、导出 ≤3s、导入 ≤10s、打印分页 ≤10s（不含系统渲染）。
- 日历虚拟化/按月预取；大列表增量更新。

### 3.5 双语与深色（REQ-UX-003/006）

- String Catalog 100% 覆盖；无 key 泄漏；无截断；复数/日期格式正确。
- 深色模式对比度；动效克制；尊重 Reduce Motion。

### 3.6 全量回归

- `1129 + 新增` tests，0 failures；UI/UX 相似度门槛（核心 ≥85%、次级 ≥80%）。
- 发布候选：签名、公证、版本号、Release Notes。

---

## 4. 未排期 / Post-V1.0

> 以下能力**不在**当前 M1.6-B/M1.7 范围；按价值与依赖排序，等待 PM 重排。

### 4.1 导入导出剩余项

- IMP-07：导入节日（需要节日数据源与农历算法）。
- IMP-08：导出习惯数据。
- IMP-12/13：从 Things/Todoist/Apple Reminders 导入。

### 4.2 自动化与外壳（原路线图 M1.6，已后移）

- AppIntents / Shortcuts（添加任务、列出今天、完成任务）。
- AppleScript 命令。
- Services 菜单。
- WidgetKit（今天/本周/清单）。
- 菜单栏快速添加 + 全局快捷键。

### 4.3 其他 P1/P2

- 时间线视图、多视图配置、看板列颜色、卡片备注预览。
- 笔记模板（TPL-03）、笔记 Markdown 导出。
- 附件重命名/下载/Quick Look/音视频预览。
- 文件夹 `⌘点击` 总览、文件夹拖拽排序。
- 习惯/专注/倒数日/便签的导入导出。
- GRDB 迁移（仅当 SwiftData 查询成为瓶颈）。

---

## 5. 如何验证

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

- 测试报告：`docs/acceptance/README.md`、`docs/acceptance/TEST_REPORT_M15_UI_POLISH.md`。
- UI/UX 对比：`docs/acceptance/README.md`、`docs/acceptance/UIUX_COMPARISON_M15_UI_POLISH.md`。
- 相似度 Rubric：`docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`。
- M1.6 规格：`docs/sprints/SPRINT_M16.md`。

---

## 6. 需要 PM 拍板

1. `SPRINT_M16.md` §9 的 Q4–Q8、Q11–Q13（设置/垃圾桶是否进备份、笔记导出、自动备份、加密、打印默认、URL 参数）。
2. M1.6-B 人力：B1 与 B2 是否并行；影响 1.5 周 vs 2.5 周。
3. 自动化/外壳（原 M1.6）是否在 M1.7 后插入为 M1.8，或推到 Post-V1.0。
