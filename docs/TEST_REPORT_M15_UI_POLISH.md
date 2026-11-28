# Veyra M1.5 UI Polish 验收报告

> 角色：Testing / Acceptance（独立于 Coding）
> 被测对象：PR `101f93a`（`feat: four-pane detail column and rail hover tooltips`）
> 分支：`feature/m1.5-ui-polish`
> 结论：**REJECT（打回，不允许合并）**
> 测试：**1000 tests, 0 failures**（无回归）

---

## 0. 结论摘要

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

## 1. 环境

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

## 2. 测试结果总览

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

## 3. 细节 1：四栏构图

### 3.1 验收步骤

1. 启动 Veyra 预览构建（1200×780），进入「收件箱」（0 个任务），确认未选中任何任务。
2. 观察窗口从左到右的四栏与第三/第四栏之间的分隔线。
3. 切到「全部任务」，点击任务行「整理季度 OKR」，确认详情栏显示。
4. 切回「收件箱」（`pruneSelection()` 清空选中），确认详情栏回到空白且分隔线不消失。
5. 点击导轨「四象限」，分别确认未选中/选中卡片两种状态。
6. 点击导轨「习惯」，确认模块面为全宽（允许）。

### 3.2 观察

| 状态 | Veyra 表现 | TickTick 对照 |
|---|---|---|
| 收件箱未选中 | 58pt 导轨 → 259.5pt 侧栏 → 441pt 列表 → 441.5pt 空白详情栏；分隔线 `#E6E6E6`，x≈758.5pt | 62pt 导轨 → 239pt 侧栏 → 464pt 列表 → 435pt 空白详情栏；分隔线 `#F4F4F4`，x≈765pt |
| 选中任务 | 详情栏显示完整任务详情；分隔线保持 | 详情栏显示；分隔线保持 |
| 清除选择 | 详情栏空白占位；分隔线**不消失** | 详情栏空白；分隔线不消失 |
| 四象限（未选中） | 导轨 → 侧栏 → 2×2 四象限 → 空白详情栏；分隔线可见 | TickTick 四象限为全宽，无常驻第四栏（产品决策差异） |
| 四象限（选中） | 详情栏显示任务；分隔线保持 | 单击任务仅高亮行（未观察到详情栏） |
| 习惯模块 | 全宽，无第四栏（允许） | 全宽 |

### 3.3 判定

**PASS。** 四个检查点全部满足：

- 四栏顺序正确；
- 未选中时第四栏为空但存在；
- 分隔线可见（且比 TickTick 略清晰，满足“必须有可见竖线”）；
- 选中/清除选择时分隔线均不消失；
- 任务面与四象限均满足；模块面全宽符合 brief。

---

## 4. 细节 2：导轨 hover

### 4.1 验收步骤

1. 将鼠标移到导轨「日历」图标上（非选中图标），观察颜色与 tooltip。
2. 将鼠标移到导轨「设置」图标上，重复观察。
3. 点击导轨「四象限」图标，确认选中态仍为 accent 高亮，且 tooltip 不阻挡点击。
4. 应用处于前台时悬停 3 秒，观察系统 `.help` tooltip 是否出现。

### 4.2 观察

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

### 4.3 复现步骤（最小）

1. 启动 Veyra 预览构建，窗口 1200×780。
2. 保持侧边栏可见，鼠标移到导轨「日历」图标中心（约窗口内 x=29pt、y=217pt）。
3. 观察：图标变深、出现浅紫圆角底；图标右侧只剩一条约 4pt 的白色圆角残片，没有“日历”文字。
4. 对「设置」图标重复，现象相同。

### 4.4 根因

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

### 4.5 修复建议（给 Coding）

1. **提升图层**：在 `ContentView` 的 `HStack` 外层用 `ZStack`/`.overlay` 绘制 tooltip，由导轨上报 hovered item 与锚点，确保绘制在侧栏之上。
2. **或改用 `NSPopover`/`.popover`**：由系统保证层级，且天然不阻挡导轨点击。
3. **或拆列**：把导轨从 `NavigationSplitView` 的 sidebar column 中拆出为独立列；这同时能修复“隐藏侧栏时导轨一起消失”的既有问题（见 §7 P1）。
4. 不建议只调大 `offset`：胶囊仍会被侧栏覆盖；也不建议只给 `SidebarRailView` 加 `.zIndex`：需要同时保证导轨整体在侧栏之上，且不裁剪 overflow。

---

## 5. UI/UX 相似度

评分口径同 `docs/UIUX_SIMILARITY_RUBRIC.md`；逐维度明细见 `docs/UIUX_COMPARISON_M15_UI_POLISH.md` §4。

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

## 6. Blocker / Major / Minor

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

## 7. 剩余 P1 / P2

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

## 8. 复测门槛

修复后必须同时满足：

1. **`1000 tests, 0 failures`**（不得删改既有测试）。
2. 导轨 tooltip 在**所有图标（含 Settings）**上可读：模块名完整显示、不被侧边栏覆盖、不阻挡点击。
3. 浅色/深色、中/英文下 tooltip 均可读；选中图标保持 accent 高亮。
4. 四栏构图不回归：未选中/选中/清除选择/四象限四种状态分隔线均可见。
5. 无新增 Blocker/Major；相似度维持核心面 ≥85%、次级面 ≥80%、无 <60% 维度。

---

## 9. 附：验收证据说明

- 本报告的所有观察均来自本轮实机截图与像素取样；TickTick 侧只读。
- 关键像素证据：
  - TickTick 分隔线：x=765pt，`#F4F4F4`；右侧空白栏 `#FFFFFF`。
  - Veyra 分隔线：x=758.5pt，`#E6E6E6`；右侧空白栏 `#F6F6FA`（与列表同色）。
  - Veyra hover 图标：`#4545B3`（`accentStrong`）vs 非 hover `#6B686C`。
  - Veyra tooltip 残片：导轨右缘 x≈56–60pt 可见白色圆角，文字区域被侧栏覆盖。
- 截图在验收会话内采集；按本轮 Testing 写权限，未写入仓库（仅保留两份文档）。
