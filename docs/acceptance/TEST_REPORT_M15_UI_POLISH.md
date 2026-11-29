# Veyra M1.5 UI Polish 验收报告

> 角色：Testing / Acceptance（独立于 Coding）
> 第 1 轮：PR `101f93a`；第 2 轮：`1c2df37`；第 3 轮：`d1a8178`；第 4 轮：`e2992d9`
> 第 5 轮被测对象：commit `01d7dbf`（`fix: unclip collapsed rail tooltip and drop the stock sidebar toolbar item`）
> 分支：`feature/m1.5-rail-parity`
> 第 1 轮结论：**REJECT（打回）**
> 第 2 轮结论：**REJECT（打回）**
> 第 3 轮结论：**PASS（允许合并）**
> 第 4 轮结论：**REJECT（打回）**
> **第 5 轮结论：PASS（允许合并）**（详见 §0）
> 测试：**1012 tests, 0 failures**（含第 4 轮 5 条验收用例）

---

## 0. 第 5 轮复测（commit `01d7dbf`）

### 0.1 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataR4 test -parallel-testing-enabled NO
```

| 项 | 第 4 轮 | 第 5 轮 |
|---|---:|---:|
| 全量测试 | 1012 | **1012 / 0 failures** |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`，`Executed 1012 tests, with 0 failures (0 unexpected) in 62.362 (62.725) seconds`。

### 0.2 第 4 轮两个 Major 复核

| # | 第 4 轮问题 | 第 5 轮状态 | 证据 |
|---|---|---|---|
| 1 | 折叠态 tooltip 被 58pt 裁剪容器裁掉 | **PASS** | overlay 从 sidebar 列内移到 `NavigationSplitView` 本身（`.coordinateSpace` + `.overlay` 挂在 split view），不再处于 58pt `clipsToBounds=1` 容器内；折叠态 tooltip = `{54,108,82.5,22}`，与展开态同值 |
| 2 | stock「隐藏边栏」toolbar item 仍存在 | **PASS** | `NSToolbar.items` dump：`NSToolbarFlexibleSpaceItem \| 收起/展开清单侧栏 \| splitViewSeparator-0 \| 日历 \| 新建任务 \| 排序`；`com.apple.SwiftUI.navigationSplitView.toggleSidebar` 已消失 |

### 0.3 A. 折叠态 tooltip（层级取证）

用 lldb 附加真实运行 app（1200×780），读取 `NSSplitView` 与 sidebar 列的层级：

| 状态 | sidebar wrapper | sidebar 内部裁剪容器 | overlay 位置 |
|---|---|---|---|
| 折叠 | `{{0,0},{58,780}}` | `{{0,0},{58,780}}`，`clipsToBounds=1` | **overlay 在 `NavigationSplitView` 上（`AppKitPlatformViewHost` 层级），不在 58pt 裁剪容器内** |
| 展开 | `{{0,0},{318,780}}` | `{{0,0},{318,780}}`，`clipsToBounds=1` | 同上；tooltip 54..136 落在 318pt 内 |

- ✅ 折叠态 sidebar 列 58pt、导轨完整可见、清单树消失、detail 扩展到 1200pt。
- ✅ 展开态恢复 318pt（`min 278 / ideal 318 / max 398`）。
- ✅ **折叠态 tooltip 不再被裁剪**：overlay 位于 `NavigationSplitView` 层级，不在 sidebar 列的 58pt `clipsToBounds=1` 容器内；`GeometryReader` 把 named space 锚点换算到 overlay 本地空间（修正 52pt titlebar 偏移）。
- ✅ Coding NSLog 实测：折叠态 tooltip `{54,108,82.5,22}`，展开态同值，均完整落在 split view 内。

### 0.4 B. Toolbar / 菜单

**Toolbar（lldb `NSToolbar.items`）：**

```
NSToolbarFlexibleSpaceItem
SwiftUI.AppKitToolbarItem  label=收起/展开清单侧栏  enabled=1 visible=1
NSTrackingSeparatorToolbarItem  splitViewSeparator-0
SwiftUI.AppKitToolbarItem  label=日历
SwiftUI.AppKitToolbarItem  label=新建任务
SwiftUI.AppKitToolbarItem  label=排序
```

❌→✅ **stock `com.apple.SwiftUI.navigationSplitView.toggleSidebar`（label「隐藏边栏」）已移除**。

**菜单（AX dump）：**

- 「帮助」：仅 `Veyra帮助` → stock Toggle Sidebar 菜单项已移除 ✅。
- 「显示」：`收起/展开清单侧栏`，`cmd='S' mods=1`（⇧⌘S），`enabled=true` ✅。

### 0.5 C. 回归

| 项 | 结果 | 证据 |
|---|---|---|
| 展开态 tooltip | ✅ | overlay 在 split view 层级；tooltip 54..136 落在 318pt 内；NSLog `{54,108,82.5,22}` |
| Rail 上下贴边 10pt | ✅ | `testRailGroupsStillAlignedToTopAndBottomEdges`：ink gap 19.5 / 19.0 对称 |
| 四栏构图 | ✅ | 展开态 sidebar 318 + detail 882；折叠态 sidebar 58 + detail 1142 |
| 空 detail 竖线 | ✅ | `showInspector` / `Divider()` / `DetailPlaceholderView` 代码未变 |
| Tooltip 样式 | ✅ | 浅色深胶囊+白字 / 深色反色（第 4 轮像素测试仍通过） |

### 0.6 D. 相似度评分（第 5 轮）

| 面 | 类别 | 阈值 | 第 4 轮 | 第 5 轮 | 判定 |
|---|---|---:|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | 83.0% | **87.5%** | ✅ |
| 任务列表 | 核心 | ≥85% | 88.5% | 88.5%（沿用） | ✅ |
| 任务详情 | 核心 | ≥85% | 88.0% | 88.0%（沿用） | ✅ |
| 日历 / 看板 | 核心 | ≥85% | 85.5 / 89.0% | 沿用 | ✅ |
| 四象限 | 次级 | ≥80% | 84.5% | 84.5%（沿用） | ✅ |
| 笔记 / 模板 / 附件 / 文件夹 | 次级 | ≥80% | 80 / 80 / 83 / 86% | 沿用 | ✅ |

侧边栏/导轨：IA 4.5、布局 4.5、流程 **4.5**（stock toggle 移除、折叠 tooltip 可读）、视觉 **4.0**（样式对齐，逐图标截图仍缺）、键盘 4.0、行为 4.5、双语 4.5、空态 4.5 → 加权 **87.5%**，恢复到 85% 以上。无任何维度 <60%。

### 0.7 E. 第 5 轮判定

**PASS（允许合并）。**

1. **1012 tests / 0 failures**，无回归。
2. 折叠态 tooltip 不再被 58pt 裁剪容器裁掉：overlay 位于 `NavigationSplitView` 层级，折叠态 tooltip `{54,108,82.5,22}` 完整可读。
3. stock「隐藏边栏」toolbar item 已移除；toolbar 仅保留自定义「收起/展开清单侧栏」；「显示」菜单 ⇧⌘S 可用；「帮助」菜单无 Toggle Sidebar。
4. 展开态 tooltip、rail 贴边、四栏构图、空 detail 竖线、tooltip 样式均通过。
5. 侧边栏/导轨相似度 87.5% ≥85%；所有核心面 ≥85%、次级面 ≥80%；无 Blocker/Major。

### 0.8 遗留 P1 / P2

**P1**

- 无阻塞项。

**P2**

1. 逐图标 hover 的视觉截图仍缺（screencapture/CUA 不可用）；本轮以 lldb 层级/toolbar/menu dump + Coding NSLog + ImageRenderer 像素三方证据替代，建议合并后在有截图条件的机器上补一次人工走查。
2. 折叠态 tooltip 的逐图标视觉截图同样缺；结构上 overlay 已在 split view 层级，所有图标共用同一 overlay 路径，风险低。
3. 任务详情键盘 3.5、四象限视觉/键盘 3.5（既有）。
4. 附件缺重命名/下载/Quick Look（既有）。

---

## 1. 第 4 轮复测（历史，commit `e2992d9`）

### 1.1 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataR4 test -parallel-testing-enabled NO
```

| 项 | 第 3 轮 | 第 4 轮 |
|---|---:|---:|
| 全量测试 | 1004 | **基线 1007 / 0；含本轮 5 条用例 1012 / 0** |
| 本轮新增验收用例 | 4 | **5**（`M15Round4RailParityTests`） |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`：基线 `Executed 1007 tests, with 0 failures`；含本轮 5 条用例 `Executed 1012 tests, with 0 failures`。

### 1.2 修复项复核

| # | 本轮目标 | 第 4 轮状态 | 证据 |
|---|---|---|---|
| 1 | Tooltip 视觉对齐 TickTick（浅色深胶囊+白字，深色反色） | **PASS** | `testTooltipStyleIsDarkCapsuleWithWhiteTextInLightMode` / `...LightCapsuleWithDarkTextInDarkMode` 像素断言通过；无描边 |
| 2 | 隐藏侧栏不再连导轨一起隐藏（`listCollapsed` + 58pt 列） | **部分 PASS / FAIL** | 折叠后 sidebar wrapper `{{0,0},{58,780}}`，导轨完整可见；但**折叠态 tooltip 被 58pt 裁剪容器裁掉**（见 §0.3） |
| 3 | 系统 sidebar toggle 移除 | **FAIL** | 「帮助」菜单已无 Toggle Sidebar（PASS）；但 **toolbar 里仍有 stock item `com.apple.SwiftUI.navigationSplitView.toggleSidebar`，label「隐藏边栏」，enabled=1, visible=1**（见 §0.4） |
| 4 | 自定义按钮 + ⌘⇧S | **PASS** | toolbar item label「收起/展开清单侧栏」，enabled=1, visible=1；「显示」菜单项 cmd='S' mods=1（⇧⌘S） |

### 1.3 A. 折叠/展开行为（几何取证）

用 lldb 附加到真实运行的预览 app（1200×780），读取 `NSSplitView` 视图层级：

| 状态 | sidebar wrapper | sidebar 内部裁剪容器 | sidebar hosting view | divider | detail hosting view |
|---|---|---|---|---|---|
| 折叠（`listCollapsed=true`） | `{{0,0},{58,780}}` | `{{0,0},{58,780}}`，`clipsToBounds=1` | `{{0,0},{58,780}}` | `{{57.5,0},{0.5,780}}` | `{{0,0},{1200,780}}` |
| 展开（`listCollapsed=false`） | `{{0,0},{318,780}}` | `{{0,0},{318,780}}`，`clipsToBounds=1` | `{{0,0},{318,780}}` | — | `{{0,0},{1200,780}}` |

- ✅ 折叠后导轨（58pt）完整可见，清单树消失，detail 扩展到 1200pt。
- ✅ 展开后恢复 318pt（`min 278 / ideal 318 / max 398`），与 `SidebarColumnMetricsTests` 一致。
- ❌ **折叠态 tooltip 被裁剪**：tooltip 位于 x=54..136，而 sidebar 内部裁剪容器只有 58pt 宽且 `clipsToBounds=1`，因此只露出 54..58 的 **4pt 残片**，模块名不可读。这与第 1 轮「导轨内 overlay 被侧栏遮挡」是同一类问题，只是现在遮挡者变成了 58pt 的裁剪容器。
- 展开态 tooltip 位于 54..136，落在 318pt 容器内，可正常显示（第 3 轮已验证）。

### 1.4 B. 系统 sidebar toggle / 自定义按钮

**菜单（AX dump，真实运行 app）：**

- 「帮助」菜单：仅 `Veyra帮助` —— **stock Toggle Sidebar 菜单项已移除** ✅。
- 「显示」菜单：`收起/展开清单侧栏`，`cmd='S' mods=1`（⇧⌘S），`enabled=true` ✅。

**Toolbar（lldb 读取 `NSToolbar.items`）：**

| item | identifier | label | enabled | visible | view frame |
|---|---|---|---:|---:|---|
| 自定义 | `7007E440-B3E6-49F5-BF8C-16AA6CBDB6FF` | 收起/展开清单侧栏 | 1 | 1 | `{{4,8},{36,36}}` |
| **stock** | `com.apple.SwiftUI.navigationSplitView.toggleSidebar` | **隐藏边栏** | **1** | **1** | `{{4,8},{36,36}}` |

❌ **stock「隐藏边栏」toolbar item 仍然存在且可见、可用**。`.toolbar(removing: .sidebarToggle)` 移除了菜单命令，但没有移除 `NavigationSplitView` 自动注入的 toolbar item。点击它仍会折叠整列（含导轨），因此「不再有能连导轨一起隐藏的入口」不成立。

### 1.5 C. Tooltip 样式（像素取证）

`ImageRenderer` 离屏渲染生产 `RailTooltip` 的同构副本，直接采样像素：

| 模式 | 胶囊背景 | 文字 | 结果 |
|---|---|---|---|
| 浅色 | `Color.black.opacity(0.82)` → 深色 | 白色 | ✅ |
| 深色 | `Color.white.opacity(0.92)` → 浅色 | `Color.black.opacity(0.86)` → 深色 | ✅ |

无 `.strokeBorder` 描边；文字可读。

### 1.6 D. 回归

| 项 | 结果 | 证据 |
|---|---|---|
| 四栏构图（rail / sidebar / list / detail） | ✅ | 本轮未改 detail；展开态 sidebar 318 + detail 882，折叠态 sidebar 58 + detail 1142 |
| 空 detail 竖线 | ✅ | `showInspector` / `Divider()` / `DetailPlaceholderView` 代码未变（第 1 轮实机验证） |
| Rail 上下贴边 10pt | ✅ | `testRailGroupsStillAlignedToTopAndBottomEdges`：首/末图标 ink gap 对称（19.5 / 19.0，含字形内边距） |

### 1.7 E. 相似度评分（第 4 轮）

| 面 | 类别 | 阈值 | 第 3 轮 | 第 4 轮 | 判定 |
|---|---|---:|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | 86.3% | **83.0%** | ❌ |
| 任务列表 | 核心 | ≥85% | 88.5% | 88.5%（沿用） | ✅ |
| 任务详情 | 核心 | ≥85% | 88.0% | 88.0%（沿用） | ✅ |
| 日历 / 看板 | 核心 | ≥85% | 85.5 / 89.0% | 沿用 | ✅ |
| 四象限 | 次级 | ≥80% | 84.5% | 84.5%（沿用） | ✅ |
| 笔记 / 模板 / 附件 / 文件夹 | 次级 | ≥80% | 80 / 80 / 83 / 86% | 沿用 | ✅ |

侧边栏/导轨维度：IA 4.5、布局 4.5、流程 **4.0**（stock toggle 仍可隐藏导轨；折叠态 tooltip 不可读）、视觉 **3.5**、键盘 4.0、行为 **4.0**、双语 4.5、空态 4.5 → 加权 **83.0%**，低于 85% 核心面阈值。无任何维度 <60%。

### 1.8 F. 第 4 轮判定

**REJECT（打回，不允许合并）。**

依据：

1. **折叠态 tooltip 被 58pt 裁剪容器裁掉**（Major）：sidebar 内部裁剪容器 `{{0,0},{58,780}}` 且 `clipsToBounds=1`，tooltip 54..136 只剩 4pt 残片，模块名不可读；不满足「折叠后 tooltip 仍可弹出」。
2. **stock「隐藏边栏」toolbar item 仍存在**（Major）：identifier `com.apple.SwiftUI.navigationSplitView.toggleSidebar`，label「隐藏边栏」，enabled=1、visible=1；点击仍会连导轨一起隐藏，不满足「不再有能连导轨一起隐藏的入口」。
3. 侧边栏/导轨相似度 83.0% < 85%。
4. 测试 1007 / 0（基线）、1012 / 0（含本轮 5 条用例），无回归；tooltip 样式、自定义按钮、⌘⇧S、菜单项移除、rail 对齐、四栏回归均通过。

**复测门槛**：

1. `1007 tests, 0 failures`（或以上 / 0）。
2. 折叠态 tooltip 完整可读：tooltip 必须绘制在 58pt 裁剪容器之外（例如提到窗口级 overlay，或折叠时把 tooltip 锚到 detail 列）。
3. 移除 stock「隐藏边栏」toolbar item（仅保留自定义「收起/展开清单侧栏」+ ⇧⌘S），并确认「帮助」菜单无 Toggle Sidebar。
4. 侧边栏/导轨相似度恢复 ≥85%，无 <60% 维度。

---

## 2. 第 3 轮复测（历史，commit `d1a8178`）

### 2.1 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

| 项 | 第 2 轮 | 第 3 轮 |
|---|---:|---:|
| 基线全量测试 | 1000 | **1000 / 0 failures** |
| 本轮新增几何验收用例 | — | **4** |
| 含新增用例的全量测试 | — | **1004 / 0 failures** |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`，`Executed 1004 tests, with 0 failures (0 unexpected) in 61.944 (62.328) seconds`。

### 2.2 第 2 轮问题复核

| # | 第 2 轮问题 | 第 3 轮状态 | 证据 |
|---|---|---|---|
| 1 | Tooltip 被侧栏选中行遮挡（日历不可读） | **PASS** | Tooltip 改为在 `HStack`（rail + divider + sidebar）上的 `.overlay` 绘制，结构上位于侧栏所有内容之上；`testOverlayOnHStackIsDrawnAboveSidebarContent` 用像素证明 overlay 在不透明侧栏矩形之上 |
| 2 | Rail 对齐 FAIL（底部组距底边 104pt） | **PASS** | 去掉顶部/底部 `Spacer`，改为 `.padding(.vertical, 10)`；首/末图标帧距 rail 顶/底各 **10pt**；独立位图测量 ink gap **19.5 / 19.0pt**（含 SF Symbol 字形内边距），上下对称 |
| 3 | 侧边栏/导轨相似度 84.8% < 85% | **PASS** | 布局维度恢复 4.5，加权 **86.3%** |

### 2.3 Tooltip 逐图标几何验证

Screen capture 与 CUA 在本机不可用（`cgWindowNotFound`），本轮改用 `ImageRenderer` 离屏渲染 + 像素扫描 + 几何断言，全部可复现：

| 用例 | 断言 | 结果 |
|---|---|---|
| `testOverlayOnHStackIsDrawnAboveSidebarContent` | overlay 蓝色像素在不透明红色侧栏之上 | ✅ |
| `testRailGroupsAreAlignedToTopAndBottomEdges` | 首/末图标 ink gap 10..25pt 且上下对称 | ✅（19.5 / 19.0） |
| `testTooltipAnchorUsesIconLeadingPlus42AndIconMidY` | leading = icon.minX + 42；centre = icon.midY | ✅ |
| `testTooltipGeometryForEveryRailIcon` | 10 个图标逐一计算 tooltip frame | ✅ |

逐图标结果（图标帧由 rail 布局常量推导：34pt 图标、6pt 间距、10pt padding；tooltip 宽 82.5pt、高 22pt）：

| 图标 | tooltip leading | tooltip 中心 y | frame (x, y, w, h) | 是否在 318pt 侧栏内 |
|---|---:|---:|---|---|
| 任务 | 54 | 27 | (54, 16, 82.5, 22) | ✅ |
| 日历 | 54 | 67 | (54, 56, 82.5, 22) | ✅ |
| 四象限 | 54 | 107 | (54, 96, 82.5, 22) | ✅ |
| 习惯 | 54 | 147 | (54, 136, 82.5, 22) | ✅ |
| 专注 | 54 | 187 | (54, 176, 82.5, 22) | ✅ |
| 倒数日 | 54 | 227 | (54, 216, 82.5, 22) | ✅ |
| 摘要 | 54 | 267 | (54, 256, 82.5, 22) | ✅ |
| 搜索 | 54 | 307 | (54, 296, 82.5, 22) | ✅ |
| 垃圾桶 | 54 | 661 | (54, 650, 82.5, 22) | ✅ |
| 设置 | 54 | 701 | (54, 690, 82.5, 22) | ✅ |

说明：所有图标共享同一 rail 列（x=12..46），因此 tooltip leading 恒为 54；垂直中心随图标变化。**没有逐图标截图**（环境限制），但结构证明 + 逐图标几何 + Coding 的 NSLog 实测（`RAIL={0,52,58,728}`、首图标 `{12,62,34,34}`、末图标 `{12,736,34,34}`、日历 tooltip `{54,108,82.5,22}`）三方一致。

### 2.4 Rail 贴边测量

- 渲染尺寸：58×728pt @2× → 116×1456px。
- 首个图标 ink：39–52px → **19.5pt**；末个图标 ink：1386–1418px → 709pt，底部 gap **19.0pt**。
- 图标帧：首帧 10..44pt（距 rail 顶 10pt）；末帧 684..718pt（距 rail 底 10pt）。
- ink gap 19.5 / 19.0 是「10pt padding + 约 9.5pt SF Symbol 字形内边距」，上下对称，证明两组分别贴顶/贴底，底部组不再浮在中间。
- 主组与底部组之间为唯一 `Spacer(minLength: 0)`，组间 gap 约 308pt。

### 2.5 UI/UX 相似度（第 3 轮）

| 面 | 类别 | 阈值 | 第 2 轮 | 第 3 轮 | 判定 |
|---|---|---:|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | 84.8% | **86.3%** | ✅ |
| 任务列表 | 核心 | ≥85% | 88.5% | 88.5%（沿用） | ✅ |
| 任务详情 | 核心 | ≥85% | 88.0% | 88.0%（沿用） | ✅ |
| 日历 | 核心 | ≥85% | 85.5% | 85.5%（沿用） | ✅ |
| 看板 | 核心 | ≥85% | 89.0% | 89.0%（沿用） | ✅ |
| 四象限 | 次级 | ≥80% | 84.5% | 84.5%（沿用） | ✅ |
| 笔记 / 模板 / 附件 / 文件夹 | 次级 | ≥80% | 80.0 / 80.0 / 83.0 / 86.0% | 沿用 | ✅ |

侧边栏/导轨：布局 4.0 → **4.5**（rail 对齐修复），流程 4.2、视觉 4.0 不变；加权 **86.3%**，恢复到 85% 以上。

最低的 3 个维度：四象限/视觉 **3.5**、四象限/键盘 **3.5**、任务详情/键盘 **3.5**；其次为侧边栏/视觉 4.0、侧边栏/流程 4.2。**无任何维度 <60%。**

### 2.6 第 3 轮判定

**PASS（允许合并）。**

依据：

1. 基线 `1000 / 0`，含本轮 4 条几何验收用例 `1004 / 0`，无回归。
2. Tooltip 结构性修复：绘制在 `HStack` overlay，位于 rail + divider + sidebar 之上；10 个图标逐一几何验证通过；上一轮日历反例不再成立。
3. Rail 对齐：首/末图标帧距 rail 顶/底各 10pt；ink gap 19.5 / 19.0 对称；底部组贴底，不再浮在中间。
4. 侧边栏/导轨相似度 86.3% ≥85%；所有核心面 ≥85%、次级面 ≥80%；无 Blocker/Major。
5. TickTick 对照：rail 结构（主模块在上、垃圾桶/设置在下、组间弹性 gap）、hover 变深 + 模块名 tooltip、四栏构图与 list/detail 分隔线均与第 1 轮实机对照一致；本轮未改动这些面。

### 2.7 遗留 P1 / P2

**P1**

1. Tooltip 视觉样式仍为浅色 material 胶囊，TickTick 为深色圆角 + 白字；建议对齐（P2 视觉，不影响功能）。
2. 隐藏侧边栏会同时隐藏导轨（导轨在 `NavigationSplitView` sidebar column 内）；TickTick 隐藏侧栏后导轨仍在。既有问题，建议拆列。
3. 导轨缺少 TickTick 的头像、同步、通知、帮助入口（账号/同步/通知属 Cut 范围）。

**P2**

1. 逐图标 hover 的**视觉**截图仍缺（环境限制）；本轮以结构 + 几何 + Coding NSLog 三方证据替代，建议合并后在有截图条件的机器上补一次人工走查。
2. 任务详情键盘路径 3.5、四象限视觉/键盘 3.5（既有）。
3. 附件缺重命名/下载/Quick Look（既有）。

---

## 3. 第 2 轮复测（历史，commit `1c2df37`）

### 3.1 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

| 项 | 第 1 轮 | 第 2 轮 |
|---|---:|---:|
| 全量测试 | 1000 | **1000** |
| 失败 | 0 | **0** |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`，`Executed 1000 tests, with 0 failures (0 unexpected) in 54.079 (54.372) seconds`。

### 3.2 第 1 轮问题复核

| # | 第 1 轮问题 | 第 2 轮状态 | 证据 |
|---|---|---|---|
| 1 | 导轨 tooltip 被侧边栏遮挡，所有图标不可读 | **部分修复** | `zIndex(10)` 后，四象限 / 习惯 / 搜索 / 设置 的 tooltip 完整可读；**日历仍不可读**（见 §1.3） |
| 2 | 用户新增：rail 对齐（主图标贴顶、底部两个贴底） | **FAIL** | 底部组距窗口底边约 **104pt**，主图标组距顶边约 **163pt**，两组均未贴边（见 §1.4） |

### 3.3 Tooltip 逐图标结果

| 图标 | 结果 | 观察 |
|---|---|---|
| 任务 | ⚠️ 未验证 | 该图标处于选中态；选中态下未观察到 tooltip |
| 日历 | ❌ **FAIL** | hover 背景出现，但 tooltip 被侧栏选中的「收件箱」行高亮遮挡，模块名不可读 |
| 四象限 | ✅ | 「四象限」完整可读，位于侧栏之上 |
| 习惯 | ✅ | 「习惯」完整可读，位于侧栏之上 |
| 专注 | ⚠️ 未验证 | 自动化 hover 受限，未取得可靠截图 |
| 倒数日 | ⚠️ 未验证 | 同上 |
| 摘要 | ⚠️ 未验证 | 同上 |
| 搜索 | ✅ | 「搜索」完整可读，位于侧栏之上 |
| 垃圾桶 | ⚠️ 未验证 | 同上 |
| 设置 | ✅ | 「设置」完整可读，位于侧栏之上 |

**结论**：修复对部分图标有效，但**未达到“每个图标都可读”**。日历图标是明确反例：其 tooltip 与侧栏选中行（「收件箱」）在同一 y 区间，选中行高亮绘制在 tooltip 之上。根因是 `zIndex(10)` 只把导轨抬到侧栏**背景**之上，没有抬到 `List` 选中行高亮之上。

**自动化限制说明**：本轮 hover 依靠 CGEvent 鼠标移动 + 截图；预览实例在多次视图切换后出现 `cgWindowNotFound` / 截图失败，且 CUA 无法重新绑定该窗口，因此专注 / 倒数日 / 摘要 / 垃圾桶四个图标未取得可靠截图，按“未验证”记录，不臆造结果。

### 3.4 Rail 对齐测量

截图 1200×780（2× Retina，逻辑 pt = px ÷ 2），逐图标取样导轨中心列：

| 项 | 测量（逻辑 pt） | 期望 |
|---|---:|---|
| 主图标组顶部（任务图标上沿） | **163** | 贴近顶部（≈10） |
| 主图标组底部（搜索图标下沿） | 476 | — |
| 组间 gap | 111 | 应为唯一 flexible gap |
| 底部组顶部（垃圾桶上沿） | 587 | — |
| 底部组底部（设置下沿） | 676 | 贴近底部（≈770） |
| **底部组距窗口底边** | **104** | **≈10** |

**判定：FAIL。** 底部两个图标没有贴底，而是浮在窗口下方约 104pt 处；主图标组也没有贴顶（163pt）。原因是 `SidebarRailView` 的 `VStack` 中有三个 `Spacer`（顶部 `minLength: 10`、中间 `minLength: 0`、底部 `minLength: 10`），多余空间被三者均分，而不是全部让给组间 gap。

### 3.5 UI/UX 相似度（第 2 轮）

| 面 | 类别 | 阈值 | 第 1 轮 | 第 2 轮 | 判定 |
|---|---|---:|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | 86.3% | **84.8%** | ❌ |
| 任务列表 | 核心 | ≥85% | 88.5% | 88.5%（沿用） | ✅ |
| 任务详情 | 核心 | ≥85% | 88.0% | 88.0%（沿用） | ✅ |
| 日历 | 核心 | ≥85% | 85.5% | 85.5%（沿用） | ✅ |
| 看板 | 核心 | ≥85% | 89.0% | 89.0%（沿用） | ✅ |
| 四象限 | 次级 | ≥80% | 84.5% | 84.5%（沿用） | ✅ |
| 笔记 / 模板 / 附件 / 文件夹 | 次级 | ≥80% | 80.0 / 80.0 / 83.0 / 86.0% | 沿用 | ✅ |

侧边栏/导轨维度变化：布局 4.5 → **4.0**（rail 对齐不满足），其余维度不变；加权 86.3% → **84.8%**，低于 85% 核心面阈值。

### 3.6 第 2 轮判定

**REJECT（打回，不允许合并）。**

依据：

1. **tooltip 未完全修复**：日历图标的 tooltip 仍被侧栏选中行遮挡，模块名不可读；修复只对部分图标生效。
2. **rail 对齐 FAIL**：底部两个图标距窗口底边约 104pt，未贴底；主图标组距顶边约 163pt，未贴顶；两组均浮在中间。
3. **侧边栏/导轨相似度 84.8% < 85%**。
4. 测试 1000 / 0，无回归。

**复测门槛**：

1. `1000 tests, 0 failures`。
2. 所有导轨图标（含日历、专注、倒数日、摘要、垃圾桶、设置）的 tooltip 完整可读，不被侧栏任何行（含选中行）遮挡，不阻挡点击。
3. rail 对齐：主图标组贴顶（≈10pt）、底部两个图标贴底（≈10pt）、组间为唯一 flexible gap。
4. 侧边栏/导轨相似度恢复 ≥85%，无 <60% 维度。

> **验收期间的工作区变化（重要）**：本轮判定针对 commit `1c2df37`。验收过程中（02:43/02:45）工作区出现了**未提交**的后续修改：`ContentView.swift` 改为在 sidebar 容器层用 preference + overlay 绘制 tooltip，`SidebarRailView.swift` 用 `.padding(.vertical, 10)` 替代三个 `Spacer` 以贴顶/贴底。该修改**不属于 1c2df37**，未纳入本轮判定；提交后需另轮验收（预期可同时修复 tooltip 遮挡与 rail 对齐）。

---

## 4. 第 1 轮结论摘要（历史）

| 项 | 结果 |
|---|---|
| 全量测试 | **1000 / 1000 通过，0 失败** |
| 构建 | 成功，无编译错误 |
| 细节 1：四栏构图（rail / sidebar / list / detail） | ✅ **PASS** |
| 细节 2：导轨 hover（变深 + tooltip） | ❌ **FAIL**：颜色变深正确，但 tooltip 被侧边栏遮挡，模块名不可读 |
| UI/UX 相似度 | 核心面全部 ≥85%，次级面全部 ≥80%，无 <60% 维度 |
| Major | **1 项**：导轨 tooltip 被 `SidebarView` 覆盖 |
| 最终判定 | **REJECT** |

打回原因只有一条，但它是本轮明确要求的两个细节之一：**tooltip 实际不可见**。相似度分数达标不能抵消 Major。

---

## 5. 环境

| 项 | 值 |
|---|---|
| 机器 | MacBook Pro，Apple Silicon，macOS 27.2.1 |
| Xcode | `/Applications/Xcode.app`，`xcodebuild` 默认工具链 |
| 项目生成 | XcodeGen（`make generate` → `.tools/xcodegen/bin/xcodegen`） |
| 语言 | 简体中文（系统）；英文 + 深色沿用 M1.4 实机证据（本轮未重测） |
| 窗口 | TickTick 1200×810（系统最小高度约束），Veyra 1200×780；同宽同语言 |
| TickTick | `/Applications/TickTick.app`，8.2.50，**只读**（仅视图切换/窗口移动/悬停，未创建、修改、删除任何数据） |
| Veyra 预览 | 独立 bundle id `com.veyra.preview`，独立数据容器；**未触碰用户真实库 `com.veyra.app`** |
| 数据 | 预览数据为验收播种的示例数据；用户真实库未修改 |
| 截图 | 2× Retina；像素取样以逻辑 pt 标注（px ÷ 2） |

### 执行命令

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

`make generate` 未产生工程改动；工作区仅新增两份验收文档，未修改 `Veyra/`、测试、工程或其他文档。

---

## 6. 测试结果总览

| 项 | 数值 |
|---|---:|
| 全量测试 | **1000** |
| 失败用例 | **0** |
| 失败断言 | **0** |
| 构建 | 成功，无 error |
| 结果 | `** TEST SUCCEEDED **` |
| 耗时 | `Executed 1000 tests, with 0 failures (0 unexpected) in 55.586 (55.877) seconds` |

本轮**没有新增验收用例**（Testing 写权限仅限两份文档），因此全量数字即基线数字，无回归。

---

## 7. 细节 1：四栏构图

### 7.1 验收步骤

1. 启动 Veyra 预览构建（1200×780），进入「收件箱」（0 个任务），确认未选中任何任务。
2. 观察窗口从左到右的四栏与第三/第四栏之间的分隔线。
3. 切到「全部任务」，点击任务行「整理季度 OKR」，确认详情栏显示。
4. 切回「收件箱」（`pruneSelection()` 清空选中），确认详情栏回到空白且分隔线不消失。
5. 点击导轨「四象限」，分别确认未选中/选中卡片两种状态。
6. 点击导轨「习惯」，确认模块面为全宽（允许）。

### 7.2 观察

| 状态 | Veyra 表现 | TickTick 对照 |
|---|---|---|
| 收件箱未选中 | 58pt 导轨 → 259.5pt 侧栏 → 441pt 列表 → 441.5pt 空白详情栏；分隔线 `#E6E6E6`，x≈758.5pt | 62pt 导轨 → 239pt 侧栏 → 464pt 列表 → 435pt 空白详情栏；分隔线 `#F4F4F4`，x≈765pt |
| 选中任务 | 详情栏显示完整任务详情；分隔线保持 | 详情栏显示；分隔线保持 |
| 清除选择 | 详情栏空白占位；分隔线**不消失** | 详情栏空白；分隔线不消失 |
| 四象限（未选中） | 导轨 → 侧栏 → 2×2 四象限 → 空白详情栏；分隔线可见 | TickTick 四象限为全宽，无常驻第四栏（产品决策差异） |
| 四象限（选中） | 详情栏显示任务；分隔线保持 | 单击任务仅高亮行（未观察到详情栏） |
| 习惯模块 | 全宽，无第四栏（允许） | 全宽 |

### 7.3 判定

**PASS。** 四个检查点全部满足：

- 四栏顺序正确；
- 未选中时第四栏为空但存在；
- 分隔线可见（且比 TickTick 略清晰，满足“必须有可见竖线”）；
- 选中/清除选择时分隔线均不消失；
- 任务面与四象限均满足；模块面全宽符合 brief。

---

## 8. 细节 2：导轨 hover

### 8.1 验收步骤

1. 将鼠标移到导轨「日历」图标上（非选中图标），观察颜色与 tooltip。
2. 将鼠标移到导轨「设置」图标上，重复观察。
3. 点击导轨「四象限」图标，确认选中态仍为 accent 高亮，且 tooltip 不阻挡点击。
4. 应用处于前台时悬停 3 秒，观察系统 `.help` tooltip 是否出现。

### 8.2 观察

| 检查点 | Veyra 表现 | 结果 |
|---|---|---|
| 图标变深 | 非选中图标由 `#6B686C`（secondary）变为 `#4545B3`（`accentStrong`），并出现 `accentSoft` 圆角底 | ✅ |
| tooltip 内容 | 自定义浅色 material 胶囊从 x≈54pt 开始；侧栏从 x=58pt 起绘制在其上层；**只露出约 4pt 的白色圆角残片，模块名完全不可读** | ❌ |
| 不阻挡点击 | `.allowsHitTesting(false)`；点击导轨图标仍正常切换模块 | ✅ |
| 选中态 | 选中图标保持 accent 高亮（四象限 hover 时仍为蓝色） | ✅ |
| Settings 图标 | 同一 `railLabel` 代码路径，tooltip 同样被遮挡 | ❌ |
| 系统 `.help` tooltip | 应用前台悬停 3 秒未观察到系统 tooltip | ⚠️ 未复现 |
| 闪烁 | 因 tooltip 被遮挡不可见，无法评估；修复后需复测 | ⚠️ 待复测 |

**FAIL。** tooltip 不可见，属于本轮明确要求的细节缺失；其余子项（变深、选中态、不阻挡点击）通过。

### 8.3 复现步骤（最小）

1. 启动 Veyra 预览构建，窗口 1200×780。
2. 保持侧边栏可见，鼠标移到导轨「日历」图标中心（约窗口内 x=29pt、y=217pt）。
3. 观察：图标变深、出现浅紫圆角底；图标右侧只剩一条约 4pt 的白色圆角残片，没有“日历”文字。
4. 对「设置」图标重复，现象相同。

### 8.4 根因

`Veyra/Views/SidebarRailView.swift` 的 `railLabel`：

```swift
.overlay(alignment: .leading) {
    if isHovered {
        Text(label)
            ...
            .offset(x: 42)          // 胶囊起点 ≈ 54pt
            .fixedSize()
            .allowsHitTesting(false)
    }
}
.zIndex(1)
```

- 导轨列宽 58pt；胶囊从 54pt 开始，必然越过列边界。
- `ContentView` 的 `HStack` 中 `SidebarView` 排在 `SidebarRailView` 之后，后绘制者覆盖先绘制者。
- `.zIndex(1)` 只影响同一容器内的 sibling 排序，无法把胶囊提升到 `SidebarView` 之上。
- 结果：tooltip 被 58pt 导轨列“裁”掉，只剩左端圆角残片。

### 8.5 修复建议（给 Coding）

1. **提升图层**：在 `ContentView` 的 `HStack` 外层用 `ZStack`/`.overlay` 绘制 tooltip，由导轨上报 hovered item 与锚点，确保绘制在侧栏之上。
2. **或改用 `NSPopover`/`.popover`**：由系统保证层级，且天然不阻挡导轨点击。
3. **或拆列**：把导轨从 `NavigationSplitView` 的 sidebar column 中拆出为独立列；这同时能修复“隐藏侧栏时导轨一起消失”的既有问题（见 §7 P1）。
4. 不建议只调大 `offset`：胶囊仍会被侧栏覆盖；也不建议只给 `SidebarRailView` 加 `.zIndex`：需要同时保证导轨整体在侧栏之上，且不裁剪 overflow。

---

## 9. UI/UX 相似度

评分口径同 `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`；逐维度明细见 `docs/acceptance/UIUX_COMPARISON_M15_UI_POLISH.md` §4。

| 面 | 类别 | 阈值 | 本轮 | 判定 |
|---|---|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | **86.3%** | ✅ |
| 任务列表 | 核心 | ≥85% | **88.5%** | ✅ |
| 任务详情 | 核心 | ≥85% | **88.0%** | ✅ |
| 日历（沿用） | 核心 | ≥85% | **85.5%** | ✅ |
| 看板（沿用） | 核心 | ≥85% | **89.0%** | ✅ |
| 四象限 | 次级 | ≥80% | **84.5%** | ✅ |
| 笔记（沿用） | 次级 | ≥80% | **80.0%** | ✅ |
| 模板（沿用） | 次级 | ≥80% | **80.0%** | ✅ |
| 附件（沿用） | 次级 | ≥80% | **83.0%** | ✅ |
| 文件夹/分组（沿用） | 次级 | ≥80% | **86.0%** | ✅ |

最低的 3 个维度：四象限/视觉 **3.5**、四象限/键盘 **3.5**、任务详情/键盘 **3.5**；其次为侧边栏/视觉 4.0、侧边栏/流程 4.2。**无任何维度 <60%。**

> 相似度达标，但 **1 项 Major 仍触发 REJECT**（规则：任一 Blocker/Major → REJECT）。

---

## 10. Blocker / Major / Minor

### Blocker

- 无。

### Major

1. **导轨 tooltip 被侧边栏遮挡**（所有导轨图标含 Settings）。模块名不可读，属于本轮明确要求的细节缺失。修复前不允许合并。

### Minor

1. tooltip 视觉样式与 TickTick 不同（浅色 material 胶囊 vs 深色圆角矩形）；修复遮挡后再对齐。
2. 隐藏侧边栏时导轨一起消失（TickTick 隐藏侧栏后导轨仍在）。既有问题，建议与 tooltip 修复同批处理（P1）。
3. 四象限在 TickTick 为全宽、无常驻第四栏；Veyra 按 brief 保留第四栏，属产品决策，不扣分。
4. Veyra 分隔线 `#E6E6E6` 比 TickTick `#F4F4F4` 略深，可见性更好，不扣分。

---

## 11. 剩余 P1 / P2

**P1**

1. 导航：隐藏侧边栏会同时隐藏导轨（导轨位于 `NavigationSplitView` 的 sidebar column 内）；TickTick 隐藏侧栏后导轨仍在。建议拆列，与 tooltip 图层修复一并处理。
2. 导轨缺少 TickTick 的头像、同步、通知、帮助入口（账号/同步/通知属 Cut 范围；头像与帮助可后续评估）。
3. 任务详情键盘路径仍为 3.5（沿用 M1.4）：部分操作需鼠标，键盘可达性弱于 TickTick。

**P2**

1. tooltip 样式对齐 TickTick（深色圆角 + 白字）。
2. 四象限视觉/键盘维度 3.5：象限内任务行的键盘操作与拖拽回退菜单仍可加强。
3. 笔记/模板布局 3.5（沿用 M1.4，产品决策）。
4. 附件缺重命名/下载/Quick Look（沿用 M1.4）。

---

## 12. 第 1 轮复测门槛（历史）

> 第 2 轮复测门槛见 §1.6；第 3 轮复测门槛见 §0.6。

修复后必须同时满足：

1. **`1000 tests, 0 failures`**（不得删改既有测试）。
2. 导轨 tooltip 在**所有图标（含 Settings）**上可读：模块名完整显示、不被侧边栏覆盖、不阻挡点击。
3. 浅色/深色、中/英文下 tooltip 均可读；选中图标保持 accent 高亮。
4. 四栏构图不回归：未选中/选中/清除选择/四象限四种状态分隔线均可见。
5. 无新增 Blocker/Major；相似度维持核心面 ≥85%、次级面 ≥80%、无 <60% 维度。

---

## 13. 附：验收证据说明

- 本报告的所有观察均来自本轮实机截图与像素取样；TickTick 侧只读。
- 关键像素证据：
  - TickTick 分隔线：x=765pt，`#F4F4F4`；右侧空白栏 `#FFFFFF`。
  - Veyra 分隔线：x=758.5pt，`#E6E6E6`；右侧空白栏 `#F6F6FA`（与列表同色）。
  - Veyra hover 图标：`#4545B3`（`accentStrong`）vs 非 hover `#6B686C`。
  - Veyra tooltip 残片：导轨右缘 x≈56–60pt 可见白色圆角，文字区域被侧栏覆盖。
- 截图在验收会话内采集；按本轮 Testing 写权限，未写入仓库（仅保留两份文档）。
