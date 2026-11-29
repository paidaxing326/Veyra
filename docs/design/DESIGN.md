# Veyra 设计系统（DESIGN.md）

| 项目 | 内容 |
|---|---|
| 文档版本 | 1.0.0 |
| 日期 | 2026-11-28 |
| 状态 | M1.2 执行版（Coding 的实现依据，Testing 的验收依据） |
| Owner | PM / Design |
| 适用范围 | macOS 14+，SwiftUI + AppKit，英文与简体中文双语 |
| 关联文档 | `PRD.md`（P0-17 视觉、P0-18 双语）、`TESTING.md`（§3.10 视觉验收、§3.11 双语验收）、`ARCHITECTURE.md` §7 |

> 本文档给的是**可实现的数值**，不是情绪板。所有颜色、字号、间距、圆角、时长都必须从第 2 章的令牌取；出现令牌之外的值视为缺陷。
> 所有 UI 文案在本章以英文书写（M1 默认语言），中文为注释说明；真正进入代码的是 `Localizable.xcstrings` 的 key，详见第 9 章。

---

## 0. 怎么用这份文档

| 读者 | 必读 | 可以跳过 |
|---|---|---|
| Coding | §2 令牌、§3 布局、§4 页面、§5 组件、§9 本地化、§12 验收点 | §1 品牌叙事 |
| Testing | §12 验收点、§7 深色、§9 本地化、§10 可访问性 | §2 数值推导 |
| PM | 全文 | — |

实现顺序建议：`VeyraTheme`（令牌）→ `SidebarRow`/`SectionHeader` → `TaskRow`/`CheckboxButton` → `TaskDetailView` 卡片化 → `RecurrenceEditor` → `CalendarView` → `QuickAddView` → `SettingsView` → 空状态 → 动效打磨。每步都可独立提 PR、独立验收。

---

## 1. 品牌与设计原则

### 1.1 品牌人格

**安静、锋利、可靠的工具。** Veyra 不是"另一个任务管理器"，而是你整天开着、几乎不会注意到它存在的那个窗口。

- **安静（Calm）**：静止时只有文字和极细的分隔线。卡片、色块、阴影只在交互发生时出现。
- **锋利（Crisp）**：所有数值精确到 pt，对齐严格，没有"大概齐"。
- **可靠（Trustworthy）**：本地优先、无账号、无云；界面不制造焦虑（不自动播放、不闪烁、不用红色催促）。
- **克制（Restrained）**：全应用只有一个强调色。颜色只用来表达**语义**（优先级、逾期、完成），从不装饰。

一句话视觉方向：**"一张排版极好的纸，叠在一个有质感的 macOS 窗口里。"**

### 1.2 十条设计原则（含取舍）

1. **静止状态不画卡片。** 列表在静止时是纯文字；hover/选中才出现圆角底色。这是"安静"的最大杠杆。
2. **每行最多两行文字、最多三个 chip。** 其余折叠成 `+N`。
3. **一个强调色。** 靛蓝只用于"当前/可操作"；优先级和状态用固定语义色。
4. **所有圆角来自 5 个令牌。** 不允许 3 / 7 / 9 / 13 这类随手值。
5. **深色模式不是反色。** 层次靠色阶和 1px 描边，不靠阴影。
6. **破坏性操作不上主视觉层级。** 删除放进 `…` 菜单，并二次确认。
7. **空状态是产品的一部分。** 每个空视图必须有：符号 + 标题 + 一句解释 + 至多一个动作。
8. **动效只响应用户输入。** 没有自动播放、没有循环、没有闪烁。
9. **图标永远比文字弱。** 统一 13–14pt、`textSecondary`，选中时才变 accent。
10. **一切数值走令牌。** 代码里出现 `Color.red` / 硬编码 hex / 魔法数字，直接判 P1 缺陷。

### 1.3 明确不做的视觉

| 不做 | 原因 |
|---|---|
| 大面积渐变、玻璃拟态堆叠 | 与"安静"冲突；且 Reduce Transparency 下会崩 |
| 插画型空状态（自绘 PNG） | 双语下无法表达抽象概念，且增加维护成本 |
| 彩色 emoji 当图标 | 跨系统渲染不一致 |
| 自定义 checkbox 图片资源 | 用 SF Symbols + 矢量绘制，支持深色与动态字体 |
| 任何 TickTick 资产 | 见第 11 章 clean-room 边界 |

---

## 2. 设计令牌（Design Tokens）

### 2.1 品牌色

| Token | Light | Dark | 用途 | 对比度 |
|---|---|---|---|---|
| `accent` | `#5B5BD6` | `#8B8BF0` | 文字、图标、选中态前景 | 5.4:1 on `surface`（light）/ 5.7:1（dark） |
| `accentFill` | `#5B5BD6` | `#5F5FDA` | 主按钮、checkbox 填充 | 白字 5.1:1 |
| `accentHover` | `#4F4FC9` | `#5252C8` | 主按钮 hover | — |
| `accentPressed` | `#4646B8` | `#4848B8` | 主按钮 pressed | — |
| `accentTint` | `#EEEFFC` | `#2A2A46` | 选中行/选中项背景 | — |
| `accentTintStrong` | `#E3E4FA` | `#2F2F55` | 选中 + hover 叠加 | — |
| `accentBorder` | `#C9C9F2` | `#3D3D6B` | 选中描边、焦点环 | — |

> `accent`（文字）与 `accentFill`（填充）在深色模式下**故意不同**：深色文字需要更亮的靛蓝，而填充上的白字需要更深的靛蓝。两者不可互换。

### 2.2 中性色

| Token | Light | Dark | 用途 |
|---|---|---|---|
| `windowBackground` | `#F5F5F7` | `#1C1C1E` | 窗口底 |
| `sidebarBackground` | `#ECECF1` | `#232326` | 侧边栏（叠加系统材质） |
| `surface` | `#FFFFFF` | `#232326` | 列表、详情底 |
| `surfaceRaised` | `#FFFFFF` | `#2C2C30` | 卡片、弹层、popover |
| `surfaceSunken` | `#F2F2F5` | `#161618` | 输入框底、代码块 |
| `separator` | `#E7E7EA` | `#38383B` | 分隔线 |
| `separatorStrong` | `#D8D8DC` | `#48484C` | 强分隔（工具栏下沿） |
| `hoverFill` | `#F4F4F6` | `#303033` | 行 hover |
| `focusRing` | `accent` | `accent` | 2pt 焦点环 |
| `scrim` | `#000000 @ 30%` | `#000000 @ 50%` | 模态遮罩 |

### 2.3 文字色

| Token | Light | Dark | 用途 | 对比度（on surface） |
|---|---|---|---|---|
| `textPrimary` | `#1D1D1F` | `#F5F5F7` | 标题、正文 | 15.9:1 / 13.9:1 |
| `textSecondary` | `#6E6E73` | `#A1A1A6` | 元信息、说明 | 4.6:1 / 6.4:1 |
| `textTertiary` | `#8E8E93` | `#7C7C81` | 图标、占位符、禁用 | 3.3:1 / 3.9:1 |
| `textOnAccent` | `#FFFFFF` | `#FFFFFF` | accent 填充上的文字 | 5.1:1 |
| `textDisabled` | `#AEAEB2` | `#555559` | 禁用控件 | — |

> **硬规则**：`textTertiary` 对比度 3.3:1，**只允许**用于非文本图标、占位符、禁用态。任何正文、日期、标签文字必须用 `textPrimary` 或 `textSecondary`（≥ 4.5:1）。

### 2.4 语义色

| 语义 | fill（light / dark） | text（light / dark） | tint（light / dark） |
|---|---|---|---|
| 优先级 高 | `#E5484D` / `#FF6B6E` | `#C93A3F` / `#FF8A8D` | `#FDECEC` / `#3A2325` |
| 优先级 中 | `#C77A0A` / `#F0A44A` | `#B45309` / `#F0A44A` | `#FDF3E2` / `#3A2E1E` |
| 优先级 低 | `#2E7CD6` / `#6FB3F5` | `#1D6FC4` / `#8CC4F8` | `#EAF2FC` / `#1E2A3A` |
| 完成 / 成功 | `#2F9E63` / `#5FD39A` | `#1F7A4A` / `#7FE0AE` | `#EAF7F0` / `#1E2E25` |
| 逾期 / 危险 | `#E5484D` / `#FF6B6E` | `#C93A3F` / `#FF8A8D` | `#FDECEC` / `#3A2325` |
| 警告 | `#C77A0A` / `#F0A44A` | `#B45309` / `#F0A44A` | `#FDF3E2` / `#3A2E1E` |

> `text` 变体在 light 模式下对白底均 ≥ 5.0:1；`fill` 变体仅用于**非文本**元素（圆点、色条、进度条），满足 3:1 图形对比要求。**不要用 `fill` 画文字。**

### 2.5 项目色板（10 色，固定）

| 名称 | Light | Dark |
|---|---|---|
| Blue | `#0A84FF` | `#409CFF` |
| Teal | `#30B0C7` | `#4FC3D9` |
| Green | `#2F9E63` | `#5FD39A` |
| Amber | `#C77A0A` | `#F0A44A` |
| Red | `#E5484D` | `#FF6B6E` |
| Pink | `#E5489B` | `#FF7AB8` |
| Purple | `#8A5CD6` | `#A87EE8` |
| Slate | `#6B7A8F` | `#94A3B8` |
| Gray | `#8E8E93` | `#A1A1A6` |
| Indigo | `#5B5BD6` | `#8B8BF0` |

项目色**只**用于三处：侧边栏色点、日历条底色、行内项目圆点。**绝不**用作文字色或背景大色块。

### 2.6 排版

字体：**SF Pro**（macOS 系统字体）。中文自动回退到 **PingFang SC**。**不要**硬编码 `"PingFangSC-Regular"`，让系统做 fallback，除非需要单独控制 CJK 字重。

| Token | Size / Line | Weight | Tracking | 用途 |
|---|---|---|---|---|
| `display` | 26 / 32 | semibold | −0.4 | Quick Add 大标题输入、空状态标题 |
| `titleScreen` | 20 / 26 | semibold | −0.2 | `navigationTitle`、日历月份 |
| `titleCard` | 15 / 20 | semibold | 0 | 卡片标题、详情字段组标题 |
| `body` | 13 / 19 | regular | 0 | 任务标题、备注、设置说明 |
| `bodyMedium` | 13 / 19 | medium | 0 | 选中行标题、按钮标签 |
| `label` | 11 / 14 | medium | 0.1 | chip、按钮、星期按钮 |
| `caption` | 11 / 15 | regular | 0.1 | 日期、计数、元信息 |
| `overline` | 10 / 12 | semibold | **仅英文 0.8** | 分组标题（SectionHeader） |

**行高说明（双语关键）**：`body` 取 19pt（1.46）而不是 18pt（1.38），是为了同时满足中文正文 1.4–1.5 的行高要求。英文略松，但换来零分支判断；不要为了英文把行高压回 18。

**中文排版规则**：

| 规则 | 说明 |
|---|---|
| 不加字距 | `tracking` 只用于英文大写 `overline`；中文加字距会散 |
| 不做小型大写 | 中文无大小写，`.uppercased()` 是空操作，禁止依赖 |
| 字重 | 中文正文用 `regular`/`medium`；`bold` 在 PingFang 下过重，只允许 `semibold` |
| 标点 | 全角标点（，。：；！？“”）不可出现在行首；系统 ICU 已处理行首禁则，**不要手动插换行** |
| 中英混排 | 源字符串在中英文之间保留一个半角空格（"按 ⌘N 新建"），不要靠 CSS 式 margin |
| 数字 | 计数、日期一律用阿拉伯数字，不用汉字数字 |
| 长文本 | 标题 `lineLimit(2)`、`truncationMode(.tail)`；chip 文本 `lineLimit(1)`，宁可缩字号也不换行 |

### 2.7 间距与栅格

4pt 基准栅格。所有 padding / gap 必须是下表之一。

| Token | 值 | 用途 |
|---|---|---|
| `space3xs` | 2 | 图标与文字之间 |
| `space2xs` | 4 | chip 内上下 |
| `spaceXs` | 6 | 紧凑行内间距 |
| `spaceSm` | 8 | 行内元素 gap、图标与标签 |
| `spaceMd` | 12 | 行内主间距、卡片内边距 |
| `spaceLg` | 16 | 区块间距、卡片内边距（大） |
| `spaceXl` | 20 | 窗口外边距 |
| `space2xl` | 24 | 分区间隔 |
| `space3xl` | 32 | 页面级留白 |

### 2.8 圆角

| Token | 值 | 用途 |
|---|---|---|
| `radiusXs` | 4 | 日历任务条、进度条 |
| `radiusSm` | 6 | 小 chip、色点、标签 |
| `radiusControl` | 10 | 按钮、输入框、菜单项 |
| `radiusRow` | 8 | 列表行（hover/选中底色） |
| `radiusCard` | 16 | 详情卡片、设置分组 |
| `radiusPanel` | 20 | Quick Add、浮动面板 |
| `radiusPill` | 7 | 高度 18–22 的 pill（近似胶囊但更方） |
| `capsule` | 999 | 真正的胶囊（全天 chip、星期选中） |

### 2.9 阴影与层次

| Token | 参数 | 用途 |
|---|---|---|
| `shadowCard` | black 6% / radius 12 / y 3 | 浅色模式下的详情卡片 |
| `shadowPanel` | black 12% / radius 24 / y 8 + black 6% / radius 8 / y 2 | Quick Add、popover |
| `shadowMenu` | black 10% / radius 16 / y 6 | 自定义菜单 |

**深色模式下阴影全部关闭**，改用 1px 描边（见 §7）。

### 2.10 材质

| 位置 | 材质 | 说明 |
|---|---|---|
| 侧边栏 | 系统 sidebar material | 由 `NavigationSplitView` 提供，**不要**再叠一层 |
| 窗口 toolbar | 系统 material | 同上 |
| Quick Add 面板 | `.regularMaterial` | 加 1px `separator` 描边 |
| 详情/列表 | 无材质（不透明） | 保证文字对比可预测 |
| Reduce Transparency | 全部替换为不透明 `sidebarBackground` | 见 §10 |

### 2.11 令牌实现骨架

```swift
import SwiftUI
import AppKit

enum VeyraColor {
    static let accent      = dynamic(light: 0x5B5BD6, dark: 0x8B8BF0)
    static let accentFill  = dynamic(light: 0x5B5BD6, dark: 0x5F5FDA)
    static let accentHover = dynamic(light: 0x4F4FC9, dark: 0x5252C8)
    static let accentTint  = dynamic(light: 0xEEEFFC, dark: 0x2A2A46)
    static let accentTintStrong = dynamic(light: 0xE3E4FA, dark: 0x2F2F55)
    static let accentBorder = dynamic(light: 0xC9C9F2, dark: 0x3D3D6B)

    static let windowBackground = dynamic(light: 0xF5F5F7, dark: 0x1C1C1E)
    static let sidebarBackground = dynamic(light: 0xECECF1, dark: 0x232326)
    static let surface       = dynamic(light: 0xFFFFFF, dark: 0x232326)
    static let surfaceRaised = dynamic(light: 0xFFFFFF, dark: 0x2C2C30)
    static let surfaceSunken = dynamic(light: 0xF2F2F5, dark: 0x161618)
    static let separator     = dynamic(light: 0xE7E7EA, dark: 0x38383B)
    static let hoverFill     = dynamic(light: 0xF4F4F6, dark: 0x303033)

    static let textPrimary   = dynamic(light: 0x1D1D1F, dark: 0xF5F5F7)
    static let textSecondary = dynamic(light: 0x6E6E73, dark: 0xA1A1A6)
    static let textTertiary  = dynamic(light: 0x8E8E93, dark: 0x7C7C81)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(.init(name: nil, dynamicProvider: { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        }) ?? NSColor(hex: light))
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

enum VeyraMetrics {
    enum Space {
        static let xs: CGFloat = 6, sm: CGFloat = 8, md: CGFloat = 12
        static let lg: CGFloat = 16, xl: CGFloat = 20, xxl: CGFloat = 24
    }
    enum Radius {
        static let xs: CGFloat = 4, sm: CGFloat = 6, control: CGFloat = 10
        static let row: CGFloat = 8, card: CGFloat = 16, panel: CGFloat = 20
    }
}

enum VeyraText {
    static let display     = Font.system(size: 26, weight: .semibold)
    static let titleScreen = Font.system(size: 20, weight: .semibold)
    static let titleCard   = Font.system(size: 15, weight: .semibold)
    static let body        = Font.system(size: 13, weight: .regular)
    static let bodyMedium  = Font.system(size: 13, weight: .medium)
    static let caption     = Font.system(size: 11, weight: .regular)
    static let overline    = Font.system(size: 10, weight: .semibold)
}
```

> **动态字体**：以上固定 size 用于精确视觉控制。macOS 的"放大文字"（Accessibility → Display → Text size）生效时，`Font.system(size:)` 不会缩放。M1.2 的要求是：**正文与标题改用语义字体**（`.body` / `.title2` / `.headline`）并在 `VeyraText` 中映射，只有 `overline` / `caption` 这类装饰性文本允许固定 size。若某处必须固定 size，需在 `+accessibility` 上加 `.dynamicTypeSize(...DynamicTypeSize.xxxLarge)` 的布局验证记录。

---

## 3. 布局与窗口

### 3.1 窗口

| 项 | 值 |
|---|---|
| 默认尺寸 | 1180 × 720 |
| 最小尺寸 | 900 × 560 |
| 侧边栏 | min 220 / ideal 260 / max 320（`@SceneStorage` 记忆） |
| 详情面板 | min 340 / ideal 380 / max 460 |
| 列表区 | 弹性，最小 360 |
| 三栏 | `NavigationSplitView(sidebar:) { content } detail: { ... }`，**不要**在 detail 里用 `HStack` 塞列表+详情（现状 `ContentView` 就是这个问题） |

### 3.2 栅格与对齐

- 侧边栏内边距：左右 8，行高 28，行内左右 8。
- 列表行：左右外缩进 8，行内左右 12，上下 6。
- 详情面板：外边距 20，卡片间距 12，卡片内边距 16。
- 所有基线对齐：同一行内的图标与文字用 `HStack(alignment: .firstTextBaseline)`，不要用 `.center` 对齐中文（中文字形基线偏高，会看起来下沉）。

### 3.3 密度

| 模式 | 行高 | 状态 |
|---|---|---|
| Comfortable（默认） | 44（单行）/ 60（双行） | M1.2 |
| Compact | 32 / 44 | P1，设置项 |

### 3.4 自适应

| 窗口宽度 | 行为 |
|---|---|
| ≥ 1100 | 三栏全开 |
| 900–1100 | 详情收窄到 340 |
| < 900 | 不允许（最小 900） |
| 侧边栏折叠 | 列表占满，`⌥⌘S` 恢复 |
| 详情关闭 | 列表占满，`⌘⇧I` 恢复 |

---

## 4. 页面规格

### 4.1 侧边栏（`SidebarView.swift`）

**现状问题**：三个 `Section` 用裸 `Label`；项目用统一的 `folder` 图标，颜色完全没体现；项目/标签区常驻两个 `TextField`，视觉噪声大；没有 Completed；没有计数；行高由系统决定（约 24pt），点击区域偏小。

**目标结构**（260pt 宽）：

```
┌ Veyra ─────────────────────────────────┐
│  SMART LISTS                            │  ← overline, textTertiary
│  ▸  tray        Inbox              3    │
│     sun.max     Today             12    │
│     calendar    Next 7 Days        5    │
│     checklist   All Tasks         41    │
│     checkmark.circle Completed     9    │  ← M1.2 新增
│                                         │
│  PROJECTS                            ＋ │  ← ＋ 只在 hover 时出现
│  ●  Work                            7   │
│  ●  Home                            2   │
│                                         │
│  TAGS                              ＋   │
│  #  deep-work                        4  │
│  #  errands                          3  │
│                                         │
│  ─────────────────────────────────────  │
│  ☑  Show Completed              ⌘⇧H    │  ← footer
└─────────────────────────────────────────┘
```

**规则**：

| 项 | 规格 |
|---|---|
| 分组标题 | `overline` 10pt semibold，`textTertiary`，上 16 / 下 6 / 左 8；**中文模式下不加 tracking、不转大写** |
| 行高 | 28pt，圆角 `radiusSm` 6，左右内边距 8，行间 1 |
| 图标 | 14pt，`textSecondary`；选中时 `accent`。项目用 **8×8 圆角 2 的色点**（`ProjectItem.colorHex`），不用 `folder` |
| 标签 | 13pt regular，`textPrimary`；选中时 `.medium` + `accent` |
| 计数 | `caption` 11pt，`textTertiary`，`.monospacedDigit()`；**为 0 时隐藏** |
| 选中 | 背景 `accentTint`，图标+文字 `accent`，计数 `accent @ 70%` |
| hover | 背景 `hoverFill`（仅未选中行） |
| 新增 | 用 `SidebarAddRow`（`plus` + "New List"），点击后变成内联 `TextField`；**不要常驻输入框** |
| 上下文菜单 | 右键项目/标签：Rename… / Delete…；Delete 必须二次确认 |
| 键盘 | `↑↓` 移动，`Enter` 进入列表，`⌫` 在重命名态生效 |

**为什么把 `TextField` 换掉**：常驻两个输入框会让侧边栏看起来像表单，而不是导航。macOS 的 Reminders/Notes 都是"点击才出现输入"的模式，噪声更低。

### 4.2 任务列表（`TaskListView.swift`）

**现状问题**：`List` + `TaskRowView` 的 `HStack` 把所有元信息塞在一行；`Image(systemName: "circle")` 当 checkbox，视觉上像图标不像控件；没有 hover/选中态设计；空状态只有一个 `ContentUnavailableView`；元信息没有优先级顺序。

**目标结构**：

```
┌ Today ─────────────────────────────── 12 tasks ┐   ← navigationTitle + navigationSubtitle
│  [ ⇅ Sort ▾ ]              [ ☑ Completed ] [ + ] │   ← toolbar
├──────────────────────────────────────────────────┤
│   ┌────────────────────────────────────────────┐ │  ← 选中：accentTint + radiusRow
│   │  ○  Submit expense report              📌  │ │
│   │     Fri 14:30 · ● Work · 2/5 · 🔺 · #finance│ │  ← meta 11/15
│   └────────────────────────────────────────────┘ │
│      ○  Book flights                              │
│         Tomorrow · 3 subtasks                     │
│      ○  Call the dentist                          │
│         Overdue 2d · 🔺                           │
└──────────────────────────────────────────────────┘
```

**行规格**：

| 项 | 规格 |
|---|---|
| 高度 | 单行 44 / 双行 60（含上下 6 内边距） |
| 水平 | 行外缩进 8，行内左 12 右 12 |
| Checkbox | 18×18，居中于整行；间距 10 |
| 标题 | `body` 13/19 regular，`textPrimary`，`lineLimit(2)` |
| 选中时标题 | `bodyMedium`（medium），颜色不变 |
| 元信息行 | `caption` 11/15，`textSecondary`，与标题间距 3 |
| 分隔线 | `.listRowSeparator(.hidden)`；行与行之间靠 1pt 间隔 + hover 底色区分 |
| 选中 | 背景 `accentTint` + 圆角 `radiusRow` 8；**不加左侧色条**（与底色重复） |
| hover | 背景 `hoverFill` + 圆角 8 |
| 已完成 | 标题 `textTertiary` + `strikethrough`；整行 opacity 0.8 |

**元信息顺序（固定，不可随意换）**：

```
[pin] [due] [project] [subtasks] [priority] [tag ×2 +N] [repeat]
```

| 元素 | 图标/形态 | 颜色 | 说明 |
|---|---|---|---|
| pin | `pin.fill` 9pt | `textTertiary` | 仅置顶任务 |
| due | `clock` 9pt + 文本 | 逾期 `dangerText` / 今天 `accent` / 未来 `textSecondary` | 格式见下 |
| project | 6×6 圆点 + 名称 | 圆点用项目色，文字 `textSecondary` | 仅跨项目视图显示 |
| subtasks | `checklist` 9pt + "2/5" | `textSecondary` | 无子任务时隐藏 |
| priority | `flag.fill` 10pt | 高 `priorityHigh` / 中 `priorityMedium` / 低 `priorityLow` | 无优先级时隐藏 |
| tag | `#name` 11pt | `textSecondary`，最多 2 个 | 超出显示 `+N` |
| repeat | `arrow.triangle.2.circlepath` 9pt | `textTertiary` | 有重复规则时显示 |

**截止日期文案（`DueTextFormatter`）**：

| 情况 | 英文 | 中文 |
|---|---|---|
| 今天 | `Today` | `今天` |
| 明天 | `Tomorrow` | `明天` |
| 7 天内 | `Fri` / `Fri 14:30` | `周五` / `周五 14:30` |
| 今年内 | `Jan 12` / `Jan 12, 14:30` | `1月12日` / `1月12日 14:30` |
| 跨年 | `Jan 12, 2027` | `2027年1月12日` |
| 逾期 | `Overdue 2d` | `逾期 2 天` |
| 全天 | 不显示时间 | 不显示时间 |

> 全部走 `Date.FormatStyle` / `Date.RelativeFormatStyle`，禁止手写 `"1月\(day)日"` 这类拼接。星期缩写用 `calendar.veryShortWeekdaySymbols`，不要硬编码 `"Fri"`。

**空状态**：见 §4.9。

**实现注意**：`List(selection:)` 保留（键盘导航和可访问性免费），但必须 `.scrollContentBackground(.hidden)` + `.background(VeyraColor.windowBackground)`；用 `.listRowBackground` 画选中底色，并**实测**是否与系统高亮叠加（若叠加则改为 `.listStyle(.plain)` + 自绘行）。

### 4.3 任务详情（`TaskDetailView.swift`）

**现状问题**：`Form` + `.formStyle(.grouped)` 让详情看起来像"系统设置"；标题和字段权重一样；标签是裸 `TextField` 输入逗号分隔；删除按钮裸露在底部（容易误点）；没有完成态提示；没有卡片层次。

**目标结构**：

```
┌ Task ────────────────────────────────────── 380pt ┐
│ ┌───────────────────────────────────────────────┐ │
│ │ ○  Submit expense report                    … │ │  ← header card
│ │    Fri 14:30 · 🔺 High · ● Work · ↻ Weekly    │ │
│ └───────────────────────────────────────────────┘ │
│  NOTES                                            │
│  ┌───────────────────────────────────────────────┐ │
│  │ Ask for the updated policy before filing.     │ │
│  └───────────────────────────────────────────────┘ │
│ ┌ Schedule ─────────────────────────────────────┐  │
│ │ All-day                                   ( ) │  │
│ │ Due date                          Fri 14:30    │  │
│ │ Start date                               —    │  │
│ │ ⚠ Start date is after the due date.          │  │
│ └───────────────────────────────────────────────┘  │
│ ┌ Organize ────────────────────────────────────┐  │
│ │ Priority   [ None ][ Low ][ Medium ][ High ] │  │
│ │ Project    ● Work                        ▾   │  │
│ │ Tags       (finance)(tax)  +               │  │
│ └───────────────────────────────────────────────┘  │
│ ┌ Repeat ──────────────────────────────────────┐  │
│ │ …（见 §4.4）                                   │  │
│ └───────────────────────────────────────────────┘  │
│ ┌ Subtasks  2 of 5 ────────────────── ▓▓▓░░░ ──┐  │
│ │ ☑ Attach receipts   ☐ Confirm policy …       │  │
│ └───────────────────────────────────────────────┘  │
│  Created Jan 3 · Modified Jan 8                    │
└────────────────────────────────────────────────────┘
```

**规则**：

| 项 | 规格 |
|---|---|
| 容器 | `ScrollView` + `VStack(spacing: 12)` + `.padding(20)`；**不用 `Form`** |
| 卡片 | `surfaceRaised` + `radiusCard` 16 + `shadowCard`（浅色）；深色用 1px 描边 |
| 卡片标题 | `overline`，`textTertiary`，下 8 |
| 标题输入 | 17/22 semibold，`display` 的缩小版；placeholder "Title" |
| 字段行 | 左标签 `caption` 11pt `textSecondary`（宽 88），右控件；行高 32 |
| 删除 | 放进 header 右侧 `…` 菜单（`Delete Task…`），点击后 `.confirmationDialog`；**不放底部按钮** |
| 完成态 | header 底部加一条 2pt `success` 色条 + "Completed Jan 8 · 2d ago" |
| 校验 | 开始 > 截止：琥珀色 `exclamationmark.triangle` + 11pt 文本，**不阻止保存** |
| 标签 | `FlowLayout` 排列 `TagPill`，末尾 `+`；点 `+` 弹出带搜索的 tag 选择器 |

**低风险实现路径**（如果不想一次性拆掉 `Form`）：保留 `Form`，但加 `.scrollContentBackground(.hidden)`、`.formStyle(.grouped)` + `.background(surface)`，并用 `.listRowBackground` 给每个 Section 画 `surfaceRaised` + 圆角 16。视觉上能达到 80%，风险为零。M1.2 允许先用这条路，M2 再换 `ScrollView`。

**删除后的安全**：`onDisappear` 里必须先判断 `task.isDeleted`（或改为在 `deleteTask` 前保存快照），否则 SwiftData 对象已被删除会崩。

### 4.4 重复规则编辑器（`RecurrenceEditor`，M1.2 补全）

**现状问题**：只有 `Menu`（频率）+ `Stepper`（间隔）+ `Picker`（repeatFrom）；weekday / monthDay / count / until 全部没有入口；`repeatFrom` 的三个选项没有任何解释，用户看不懂区别。

**目标结构**：

```
┌ Repeat ──────────────────────────────────────────┐
│  [ None ][ Daily ][ Weekly ][ Monthly ][ Yearly ]│  ← PillPicker
│                                                  │
│  Every   [ − 2 + ]  weeks                        │
│                                                  │
│  On      (S)(M)(T)(W)(T)(F)(S)                   │  ← 仅 weekly
│                                                  │
│  Ends    [ Never ][ On date ][ After  ]          │
│          [ Jan 1, 2027 ]                         │
│                                                  │
│  From    [ Original date ▾ ]                     │
│          Advances from the original due date.    │  ← 11pt 解释，随选项变化
│  ─────────────────────────────────────────────   │
│  ⓘ Every 2 weeks on Mon, Wed · 12 times          │  ← 人类可读摘要
│  Series: occurrence 3 of 12                      │
└──────────────────────────────────────────────────┘
```

**控件规格**：

| 控件 | 规格 |
|---|---|
| 频率 | `PillPicker`：高 28，`radiusPill` 7，间距 4；选中 `accentFill` + 白字，未选中 `surfaceSunken` + `textSecondary` |
| 间隔 | `Stepper`，1–365；单位标签随频率单复数变化（day/days、week/weeks、周/周） |
| 星期 | `WeekdayPicker`：7 × 28pt 圆形按钮，按 `calendar.firstWeekday` 排序；选中 `accentFill` + 白字；未选中 `surfaceSunken` + `textSecondary`；hover 描边 `accentBorder` |
| 月日 | `MonthDayPicker`：7×5 网格的 chip（高 24，宽按列均分）+ 末尾 "Last" chip；多选；1–31 之外的日期在短月自动跳过 |
| 结束 | 三选一 `PillPicker`：Never / On date / After；选 On date 出现 `DatePicker`（仅日期）；选 After 出现 `Stepper` 1–999 + "times" |
| repeatFrom | `Menu`，三项 + 下方 11pt `textSecondary` 解释 |

**repeatFrom 解释文案**：

| 值 | 英文 | 中文 |
|---|---|---|
| 原日期 | Advances from the original due date. Missed days are not skipped. | 从原定日期推进，错过的日期不会跳过。 |
| 完成日期 | Starts a new series from the day you complete it. | 以完成当天为新的起点重新计算。 |
| 日历默认 | Keeps the original schedule but skips dates already past. | 保持原计划，但跳过已经过去的日子。 |

**校验（内联，不弹窗）**：

| 情况 | 表现 |
|---|---|
| `until` 早于锚点 | 日期下方红字 "End date must be after the start date." / "结束日期不能早于开始日期。" |
| `count` 被设为 0 | 自动钳到 1，不报错 |
| 星期全不选 | 自动回落到锚点星期，并显示 "Using the due date's weekday." / "已使用截止日期的星期。" |
| 间隔 0 | 钳到 1 |

**摘要（`RecurrenceFormatter.summary(rule:)`）**：必须是**完整句子**、可本地化、可直接被测试断言。示例：

- en：`Every 2 weeks on Mon and Wed, until Jan 1, 2027`
- zh：`每 2 周的周一和周三，直到 2027年1月1日`
- en：`Every month on the last day, 12 times`
- zh：`每月最后一天，共 12 次`

**系列信息**：`seriesID != nil` 时显示 `occurrence 3 of 12` / `第 3 次，共 12 次`；`count == nil` 时只显示 `occurrence 3` / `第 3 次`。

### 4.5 月历（`CalendarView.swift`）

**现状问题**：`DayCell` 里每个格子都调用 `tasks(on:)`，42 格 × 全量过滤 = O(42N)；只有 `dueDate`，全天/定时无区别；已完成任务照常显示；点击空白格没有行为；`+3` 没有展开。

**目标结构**：

```
│  ‹   January 2027   ›              [ Today ]     │
│  MON  TUE  WED  THU  FRI  SAT  SUN              │
│  ┌────┬────┬────┬────┬────┬────┬────┐            │
│  │ 29 │ 30 │ 31 │( 1)│  2 │  3 │  4 │            │
│  │    │    │    │▓work│   │    │    │            │
│  ├────┼────┼────┼────┼────┼────┼────┤            │
│  │  5 │  6 │  7 │  8 │  9 │ 10 │ 11 │            │
│  │▓▓  │    │ +3 │    │    │    │    │            │
│  └────┴────┴────┴────┴────┴────┴────┘            │
```

**规格**：

| 项 | 值 |
|---|---|
| 单元格 | `radiusRow` 8，间距 6，`minHeight` 76（窗口高 ≥ 700 时） |
| 今天 | 日期数字 22pt accent 圆 + 白字；单元格 `accentTint @ 50%` |
| 非本月 | 日期数字 `textTertiary @ 40%`，不显示任务 |
| 周末列 | 极淡底色（light `#000000 @ 2%`，dark `#FFFFFF @ 3%`） |
| 星期表头 | `overline` 10pt `textTertiary`，**跟随 locale**（周一/周日为始） |
| 任务条 | 高 16，`radiusXs` 4，底色 = 项目色 @ 18%（light）/ 26%（dark），文字 = 项目色 text 变体 10pt medium，`lineLimit(1)` |
| 全天 vs 定时 | 全天条无时间后缀；定时条右侧带 `14:30`（9pt，`textSecondary`） |
| 溢出 | `+N` 文本按钮，点击弹出 popover 列出当天全部任务 + "New Task on Jan 9" |
| 空白格 | 单击 → 打开 Quick Add，due date 预填该日（全天） |
| 已完成 | 默认隐藏；`showCompleted` 开启时以 55% 不透明度 + 删除线显示 |
| 性能 | **必须**先 `Dictionary(grouping:by:)` 建一次索引，再渲染；禁止在 `DayCell` 里过滤全量任务 |

**性能要求**：10,000 条任务切换月份 < 100ms；索引在 `month` 变化时计算一次，不随每个 cell 重算。

### 4.6 快速添加（`QuickAddView.swift`）

**现状问题**：480×380 的 `Form` sheet；没有 Enter/Esc/⌘Enter；没有全天、标签、重复；按钮在 toolbar 上，鼠标要跑很远。

**目标结构**：

```
┌──────────────────────────────────────────────────┐
│  Add a task…                                     │  ← 26pt, 自动聚焦
│  ──────────────────────────────────────────────  │
│  [ Fri 14:30 ▾ ] [ 🔺 High ▾ ] [ ● Work ▾ ] [ + Tag ] │
│  [ ☐ All-day ]  [ ↻ Repeat ▾ ]         [ Add ]    │
└──────────────────────────────────────────────────┘
```

**规格**：

| 项 | 值 |
|---|---|
| 尺寸 | 宽 520，高自适应（min 180） |
| 容器 | `.regularMaterial` + `radiusPanel` 20 + `shadowPanel` + 1px `separator` 描边 |
| 标题输入 | 26/32 semibold，无 border，placeholder "Add a task…"，`.textFieldStyle(.plain)` |
| chip | 高 26，`radiusPill` 7，`surfaceSunken` 底 + `textSecondary`；有值时 `accentTint` + `accent` |
| 备注 | 默认折叠；点击 "Add note" 展开为 60pt `TextEditor` |
| 主按钮 | "Add"，高 28，`accentFill` + 白字，右下角 |
| 动画 | 出现 scale 0.96→1 + opacity，0.2s `smooth` |

**键盘**：

| 键 | 行为 |
|---|---|
| `Enter` | 保存并关闭 |
| `⌘Enter` | 保存并**保持打开**（连续捕获，标题清空、焦点回到标题） |
| `Esc` | 取消，不写入 |
| `Tab` | 依次聚焦 due / priority / project / tags / Add |
| `⌘D` | 打开 due 选择器 |

**Due 快捷项**（popover）：`Today` / `Tomorrow` / `This weekend` / `Next week` / `Pick a date…` / `Clear`。中文：`今天` / `明天` / `本周末` / `下周` / `选择日期…` / `清除`。

### 4.7 已完成视图（M1.2 新增）

| 项 | 规格 |
|---|---|
| 入口 | 侧边栏 `Smart Lists` 第 5 项 + `⌘5` |
| 排序 | `completedAt` 降序（永远降序，不提供切换） |
| 分组 | `Today` / `Yesterday` / `This Week` / `This Month` / `Earlier`；中文 `今天` / `昨天` / `本周` / `本月` / `更早` |
| 行 | 复用 `TaskRow`，`isCompleted` 样式 |
| 空状态 | "No completed tasks yet" / "Finished tasks show up here." |
| 与 Show Completed 的关系 | `Completed` 是独立列表；`Show Completed`（`⌘⇧H`）是在**其他列表**末尾追加一个 `Completed` 分组 |

**Show Completed 的行为约定**（避免与 P0-10 AC7 冲突）：

| 视图 | 开启后 |
|---|---|
| Inbox / All / 项目 / 标签 / 搜索 | 末尾追加 `Section("Completed")`，已完成任务在其中按完成时间倒序 |
| Today / Next 7 Days | **不生效**（这两个视图语义上只看未完成） |
| Completed 列表 | 始终显示，开关置灰 |

### 4.8 设置（`SettingsView.swift`）

**现状**：420×260 的 `Form`，只有版本和隐私两行。

**目标**：`TabView`，窗口 560×460，四个 tab。

| Tab | 内容 |
|---|---|
| **General** | Appearance（System / Light / Dark）· Language（System / English / 简体中文）· First weekday（Saturday / Sunday / Monday）· Default project · Default due date（None / Today / Tomorrow）· Sort tasks by（菜单）· Show completed tasks（开关）· Confirm before deleting（开关，默认开） |
| **Notifications** | Enable reminders（总开关）· Default reminder（None / At due time / 10 minutes before / 1 hour before / 1 day before）· 权限状态行（Denied 时显示 "Open System Settings" 按钮） |
| **Data** | Export JSON… · Import JSON… · Storage location（路径 + "Show in Finder"）· Last backup · Reset All Data…（红色，二次确认，显示任务数） |
| **About** | 图标 · 版本 / Build · "Local-first. No account. No cloud." · 仓库链接 · License (MIT) · Acknowledgements |

**行规格**：高 32，左标签 13pt `textPrimary`，右控件；分组卡片 `radiusCard` 16；tab 图标 16pt。

**Language 设置的行为（重要）**：

| 选项 | 行为 |
|---|---|
| `System`（默认） | 跟随 macOS 系统语言（`Locale.current`） |
| `English` | 写入 `AppleLanguages = ["en"]`，弹提示 "Restart Veyra to apply." |
| `简体中文` | 写入 `AppleLanguages = ["zh-Hans"]`，同样提示重启 |

> **为什么需要重启**：`.commands` 构建的菜单栏、`NSWindow` 标题、`NSAlert` 按钮在启动时就已解析；SwiftUI 的 `Text(LocalizedStringKey)` 虽然能随 `.environment(\.locale)` 部分切换，但覆盖不完整。M1.2 选择**"显式覆盖需重启"**这条可测、可控的路径；运行时无重启切换放到 M2 评估。默认 `System` 路径下不需要重启，因为系统语言变化本身会触发 relaunch。

### 4.9 空状态（`EmptyStateView`）

每个空视图都必须有明确内容，不允许空白。结构：120pt 渐变光晕（accent 12% → clear）+ 32pt accent 符号 + 15pt semibold 标题 + 13pt `textSecondary` 说明（maxWidth 280）+ 至多一个按钮。

| 视图 | 符号 | 英文 | 中文 | 动作 |
|---|---|---|---|---|
| Inbox | `tray` | Inbox is clear | 收件箱是空的 | New Task |
| Today | `sun.max` | Nothing due today | 今天没有到期任务 | Plan Tomorrow |
| Next 7 Days | `calendar` | Nothing scheduled | 这周还没有安排 | New Task |
| All | `checklist` | No tasks yet | 还没有任务 | New Task |
| Completed | `checkmark.circle` | No completed tasks yet | 还没有已完成的任务 | — |
| Project | `folder` | This list is empty | 这个清单还没有任务 | New Task |
| Tag | `tag` | No tasks with this tag | 这个标签下还没有任务 | New Task |
| Search | `magnifyingglass` | No results for “{query}” | 没有找到“{query}” | Clear Search |
| Detail（未选中） | `sidebar.right` | Select a task | 选择一个任务 | — |

**文案规则**：句子首字母大写、结尾不加句号（英文）；中文不加句号；不使用感叹号；不使用"您"。

### 4.10 工具栏与菜单

```
[ ☰ Sidebar ]  [ ☑ Completed ]   [ ⇅ Sort ▾ ]   [ 📅 Calendar ]   [ + ]
```

| 元素 | 规格 |
|---|---|
| 新建 | 24×24 圆形，`accentFill` + 白色 `plus` 13pt；`.help("New Task (⌘N)")`；`.accessibilityLabel("New Task")` |
| 显示已完成 | `Toggle(isOn:)` + `.toggleStyle(.button)`，图标 `checkmark.circle`；`.help("Show Completed (⌘⇧H)")` |
| 排序 | `Menu`（`arrow.up.arrow.down`），选项 Due Date / Priority / Title / Created / Modified / Manual + 升降序切换；当前项打勾 |
| 日历切换 | `list.bullet` / `calendar` 图标按钮；`.help("Toggle Calendar (⇧⌘C)")` |
| 标题副标题 | `.navigationSubtitle("\(count) tasks")` / `"\(count) 个任务"`（单复数走 String Catalog） |
| 菜单栏 | `File`（New Task ⌘N / New List ⇧⌘N / Export… ⇧⌘E / Import…）· `Edit`（Find ⌘F / Complete Space / Delete ⌘⌫）· `View`（Show Completed ⌘⇧H / Sort by ▸ / Calendar ⇧⌘C / Sidebar ⌥⌘S / Inspector ⌘⇧I）· `Help`（Keyboard Shortcuts ⌘⇧/） |

### 4.11 键盘快捷键总表

| 快捷键 | 行为 | 状态 |
|---|---|---|
| `⌘N` | 新建任务 | 已有 |
| `⌘⇧N` | 新建清单 | M1.2 |
| `⌘F` | 聚焦搜索 | P0-14 |
| `⌘1`–`⌘5` | Inbox / Today / Next 7 / All / Completed | M1.2 |
| `Space` | 完成/取消完成选中任务 | P0-14 |
| `⌘⌫` | 删除选中任务（确认） | P0-14 |
| `⌘⇧H` | 显示/隐藏已完成 | M1.2 |
| `⇧⌘C` | 日历/列表切换 | 已有 |
| `⌥⌘S` | 显示/隐藏侧边栏 | M1.2 |
| `⌘⇧I` | 显示/隐藏详情面板 | M1.2 |
| `⌘,` | 设置 | 已有 |
| `Esc` | 关闭弹窗 / 清除选择 | M1.2 |
| `↑↓` | 列表移动 | 系统 |
| `⌘↑ / ⌘↓` | 首/末行 | 系统 |
| `⌘⇧/` | 快捷键速查（M2） | P1 |

> 快捷键必须在 Help 菜单可见，且与 `.commands` 中注册的一致；不允许只写文档不注册。

---

## 5. 组件清单

> 每个组件都标注了"替代现有代码"，Coding 按此重构。所有组件放在 `Veyra/Views/Components/`，令牌放在 `Veyra/Views/Theme/`。

### 5.1 `SidebarRow`

```swift
struct SidebarRow: View {
    let title: LocalizedStringKey
    var systemImage: String? = nil
    var swatch: Color? = nil        // 项目色点；nil 时用 systemImage
    var count: Int? = nil           // 0 时隐藏
    let isSelected: Bool
    let action: () -> Void
}
```

| 状态 | 表现 |
|---|---|
| default | 透明背景，图标 `textSecondary`，文字 `textPrimary` |
| hover | `hoverFill` 背景 |
| selected | `accentTint` 背景，图标/文字 `accent` |
| pressed | `accentTintStrong` |
| keyboard focus | 2pt `focusRing` 内描边（圆角 6） |

尺寸：高 28，左右内边距 8，图标与文字间距 8，圆角 6。
无障碍：`.accessibilityElement(children: .combine)`、`.accessibilityLabel(title)`、`.accessibilityValue(count)`、`.accessibilityAddTraits(isSelected ? .isSelected : [])`、identifier `sidebar.<key>`。
**替代**：`SidebarView` 里的 `Label(...).tag(...)`。

### 5.2 `SectionHeader`

```swift
struct SectionHeader: View {
    let title: LocalizedStringKey
    var action: (label: LocalizedStringKey, handler: () -> Void)? = nil
}
```

- 高 20，`overline` 10pt semibold，`textTertiary`；英文 tracking 0.8，中文 tracking 0。
- 右侧可选动作（如 `+`），仅 hover 时 opacity 1→0.6。
- `.accessibilityAddTraits(.isHeader)`，让 VoiceOver 转子可跳转。
- **替代**：`List` 的 `Section("Smart Lists")`（改用 `Section { } header: { SectionHeader(...) }`）。

### 5.3 `TaskRow`

```swift
struct TaskRow: View {
    let task: TaskSnapshot
    let isSelected: Bool
    let showsProject: Bool
    let onToggle: () -> Void
    let onSelect: () -> Void
}
```

解剖（从左到右）：

| 槽位 | 宽度 | 内容 |
|---|---|---|
| checkbox | 18 | `CheckboxButton` |
| gap | 10 | — |
| 主列 | 弹性 | 标题（`body` 13/19）+ 元信息行（`caption` 11/15，间距 3） |
| gap | 8 | — |
| 右侧 | 自适应 | 最多 3 个 chip，超出 `+N` |

状态：

| 状态 | 表现 |
|---|---|
| default | 透明背景，标题 `textPrimary` |
| hover | `hoverFill`，圆角 8 |
| selected | `accentTint`，标题 `.medium` |
| completed | 标题 `textTertiary` + 删除线，整行 opacity 0.8 |
| focused（键盘） | `focusRing` 2pt 内描边 |

无障碍（**关键**）：

```swift
.accessibilityElement(children: .contain)      // 不合并，保留 checkbox 独立可点
.accessibilityLabel(task.title)                // 标题作为容器 label
.accessibilityValue(accessibilitySummary)      // 日期 + 优先级 + 子任务 + 标签
.accessibilityIdentifier("task.row.\(task.id)")
```

`accessibilitySummary` 由 `AccessibilityFormatter` 生成，例：
- en：`Due Fri 14:30, high priority, 2 of 5 subtasks, 2 tags`
- zh：`周五 14:30 截止，高优先级，子任务 2/5，2 个标签`

标题 `Text` 必须 `.accessibilityHidden(true)`，否则 VoiceOver 会读两遍。
**替代**：`TaskRowView`。

### 5.4 `CheckboxButton`

```swift
struct CheckboxButton: View {
    let isCompleted: Bool
    let isRecurring: Bool = false
    let action: () -> Void
}
```

| 状态 | 表现 |
|---|---|
| default | 18×18 圆，1.5pt 描边 `textTertiary`，透明填充 |
| hover | 描边 `accent`，内部出现 8pt `checkmark` 前景 `accent @ 40%` |
| pressed | scale 0.88（spring 0.2） |
| completed | 填充 `accentFill`，白色 11pt `checkmark`，描边消失 |
| recurring | 完成后 4pt `arrow.triangle.2.circlepath` 角标（`accent` 底白字，右下角） |
| disabled | opacity 0.4 |

动效：描边颜色 0.12s；填充 + 打勾 0.18s `snappy`；`Reduce Motion` 时改为纯 crossfade。
无障碍：`.accessibilityLabel(isCompleted ? "Mark as incomplete" : "Mark as complete")`，identifier `task.complete.<uuid>`。
**替代**：`Image(systemName: "circle")` / `"checkmark.circle.fill"`。

### 5.5 `PriorityIndicator`

```swift
struct PriorityIndicator: View {
    let priority: Int   // 0–3
    var style: Style = .flag   // .flag | .dot | .bar
}
```

| priority | 符号 | 颜色 |
|---|---|---|
| 0 | 不渲染 | — |
| 1 | `flag.fill` 10pt | `priorityLow` |
| 2 | `flag.fill` 10pt | `priorityMedium` |
| 3 | `flag.fill` 10pt | `priorityHigh` |

`.dot` 样式：6×6 圆，用于列表元信息；`.bar` 样式：3×12 圆角 2 竖条，用于详情 header。
无障碍：`.accessibilityLabel("High priority")` / `高优先级`；**不能只靠颜色**（必须同时有符号）。

### 5.6 `TagPill`

```swift
struct TagPill: View {
    let name: String
    var color: Color = VeyraColor.textSecondary
    var isRemovable: Bool = false
    var action: (() -> Void)? = nil
}
```

- 高 20，左右内边距 8，圆角 `radiusPill` 7，`surfaceSunken` 底，文字 11pt medium `textSecondary`。
- 可删除时右侧 `xmark` 9pt（hover 时出现）。
- 点击 → 按标签筛选。
- 无障碍：label `#name`；删除按钮独立 label "Remove tag"。
- **替代**：`Text("#\(tag)")`。

### 5.7 `CountBadge`

- 高 16，最小宽 16，圆角胶囊，`surfaceSunken` 底，11pt `textTertiary`，`.monospacedDigit()`。
- 用于侧边栏计数、日历 `+N`、搜索结果数。

### 5.8 `EmptyStateView`

```swift
struct EmptyStateView: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var action: (label: LocalizedStringKey, handler: () -> Void)? = nil
}
```

- 垂直居中，整体 maxWidth 320。
- 背景：120pt `Circle` 填充 `RadialGradient(accent @ 12% → clear)`。
- 符号 32pt `accent`，标题 `titleCard` 15 semibold，说明 `body` 13 `textSecondary`，间距 12。
- 动作按钮：`bordered` 样式，高 28，`accent` 文字。
- 无障碍：`.accessibilityElement(children: .combine)`，标题 `.isHeader`。

### 5.9 `WeekdayPicker`

```swift
struct WeekdayPicker: View {
    @Binding var weekdays: Set<Int>   // 1 = 周日 … 7 = 周六
    let firstWeekday: Int             // 1 / 2
}
```

- 7 个 28×28 圆形按钮，水平间距 6，**按 `firstWeekday` 排序**。
- 选中：`accentFill` + 白字 11pt semibold；未选中：`surfaceSunken` + `textSecondary`。
- hover：描边 `accentBorder`。
- 全部取消选中时自动回落到锚点星期。
- 无障碍：每个按钮 label "Monday" / "周一"，`.isSelected` trait，identifier `repeat.weekday.<n>`。
- 中文：按钮内显示单字 `一 二 三 四 五 六 日`（不显示"周一"），英文 `M T W T F S S`。

### 5.10 `MonthDayPicker`

- 7×5 网格 chip（高 24，间距 4），显示 1–31；末尾 "Last" / "最后一天"。
- 多选；选中 `accentTint` + `accent` 文字。
- 短月不存在的日期（如 2 月 30 日）不禁用，运行时自动跳过（`RecurrenceEngine` 已处理）。
- 无障碍：identifier `repeat.monthday.<n>`，Last 为 `repeat.monthday.last`。

### 5.11 `PillPicker`

```swift
struct PillPicker<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> LocalizedStringKey
}
```

- 高 28，圆角 7，间距 4；选中 `accentFill` + 白字，未选中 `surfaceSunken` + `textSecondary`。
- 用于：重复频率、结束方式、设置里的外观/语言。
- 无障碍：`.accessibilityElement(children: .contain)` + 每个 option 单独 button；支持 `←→` 移动。

### 5.12 `ChipButton`（Quick Add 专用）

- 高 26，圆角 7，`surfaceSunken` 底，11pt medium。
- 有值：`accentTint` + `accent` + 前置图标（`clock` / `flag` / 项目色点）。
- 无值：`surfaceSunken` + `textSecondary` + `+` 图标。
- 点击弹 popover，宽度 240。

### 5.13 `DetailCard`

```swift
struct DetailCard<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
}
```

- `surfaceRaised` + `radiusCard` 16 + `shadowCard`（浅色）/ 1px `separator` 描边（深色）。
- 内边距 16；标题 `overline`，下 10。
- 无障碍：标题 `.isHeader`。

### 5.14 `SettingRow`

- 高 32；左标签 13pt `textPrimary`（minWidth 140），右控件 `frame(maxWidth: 260)`。
- 说明文字（可选）在标签下方 11pt `textSecondary`。
- 无障碍：`.accessibilityElement(children: .combine)`，label 为标签文字。

### 5.15 `ProgressBar`

- 高 2pt，圆角 1，轨道 `separator`，填充 `accent`。
- 用于子任务进度；宽度 120，右侧 "2 of 5" / "2/5"。
- 无障碍：`.accessibilityValue("2 of 5 completed")`。

### 5.16 `FlowLayout`

- 用 Swift `Layout` 协议实现（macOS 13+），用于标签排布。
- 行间距 6，列间距 6。
- **必须**支持 Reduce Transparency 无关，但要在 `xLarge` 字号下换行正确。

### 5.17 `GradientOrb`

- 120pt 圆形，`RadialGradient(colors: [accent.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: 60)`。
- 只用于空状态，不加动画。

### 5.18 `SidebarAddRow`

- `plus` 13pt + "New List" / "新建清单"，`textTertiary`，高 28。
- 点击后原地切换为 `TextField`（自动聚焦，`onSubmit` 提交，`Esc` 取消）。
- 提交空字符串 → 静默忽略。

---

## 6. 动效与微交互

### 6.1 令牌

| Token | 值 | 用途 |
|---|---|---|
| `durationMicro` | 0.12s | 颜色、透明度 |
| `durationFast` | 0.18s | 打勾、chip 状态 |
| `durationBase` | 0.24s | 弹层、行插入 |
| `durationSlow` | 0.32s | 大面板 |
| `springSnappy` | response 0.28 / damping 0.85 | 按钮、checkbox |
| `springSmooth` | response 0.40 / damping 0.90 | 面板、sheet |
| `springBouncy` | response 0.32 / damping 0.72 | checkbox 完成（唯一允许弹的场合） |

### 6.2 交互表

| 交互 | 动效 | 时长 |
|---|---|---|
| checkbox 点击 | scale 1→0.88→1（`springBouncy`）+ 填充 crossfade + 打勾 trim 0→1 | 0.22 |
| 行 hover | 背景色 ease-out | 0.10 |
| 行选中 | 背景色 crossfade + 标题 weight 变化 | 0.15 |
| 行插入（新建/重复生成） | opacity 0→1 + `move(edge: .top)` 8pt | 0.20 `springSnappy` |
| 行删除 | opacity 1→0 + scale 0.98 | 0.16 |
| 详情切换任务 | `.id(task.id)` + `.transition(.opacity)` | 0.15 |
| 侧边栏选中 | 背景色 crossfade | 0.12 |
| Quick Add 出现 | scale 0.96→1 + opacity | 0.20 `springSmooth` |
| Quick Add 消失 | opacity 1→0 + scale 0.98 | 0.15 |
| 日历切月 | `move(edge:)` + opacity（方向随前后） | 0.22 `springSnappy` |
| popover 出现 | opacity + scale 0.98→1 | 0.15 |
| 完成 toast | 从底部上移 8pt + opacity | 0.24 |

### 6.3 禁止

- 禁止自动播放的动画（进场、循环）。
- 禁止 `repeatForever`。
- 禁止在 `onAppear` 里做位移动画。
- 禁止用动画掩盖加载（用骨架屏或直接显示）。

### 6.4 Reduce Motion

```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion
```

| 原动效 | Reduce Motion 下 |
|---|---|
| scale / move / slide | **仅 opacity**，0.15s |
| checkbox bounce | 直接切换，无缩放 |
| 日历切月滑动 | crossfade |
| toast 上移 | 直接出现 |

### 6.5 Reduce Transparency

```swift
@Environment(\.accessibilityReduceTransparency) private var reduceTransparency
```

材质 → 不透明 `sidebarBackground` / `surfaceRaised`。Quick Add 面板变为纯色卡片。

---

## 7. 深色模式规则

**核心：深色不是反色。** 浅色靠"白底 + 阴影"表达层次，深色靠"色阶 + 描边"。

| # | 规则 |
|---|---|
| 1 | 背景不用纯黑（`#000000`）。窗口 `#1C1C1E`，下沉层 `#161618`，最深的 popover `#161618` |
| 2 | 文字不用纯白。主文字 `#F5F5F7`，次文字 `#A1A1A6` |
| 3 | 层次靠 `surfaceSunken < surface < surfaceRaised` 三级色阶 |
| 4 | 浅色用阴影的地方，深色一律换成 1px `#FFFFFF @ 8%` 描边 |
| 5 | 强调色分两套：`accent`（文字/图标，`#8B8BF0`）与 `accentFill`（填充，`#5F5FDA`） |
| 6 | 选中态背景 `accentTint` 是**深靛蓝**（`#2A2A46`），不是半透明靛蓝叠加 |
| 7 | 语义色只用 **dark 变体**；`#E5484D` 直接放深色底上对比不足，必须用 `#FF6B6E` |
| 8 | 图片/符号用 `.renderingMode(.template)` + 语义色；禁止预着色 PNG |
| 9 | 分隔线 `#FFFFFF @ 8%`，不画纯灰实线 |
| 10 | 进度条轨道 `#FFFFFF @ 10%`，填充仍是 `accent` |
| 11 | 项目色在深色下用 dark 变体，饱和度略降、明度提升 |
| 12 | 材质只在侧边栏/toolbar；列表和详情必须不透明 |

**禁止清单**（出现即 P1 缺陷）：

- `Color.black` 作为背景
- `Color.white` 作为文字
- `opacity(0.5)` 直接叠在图片上代替深色适配
- 浅色阴影在深色下保留
- 用 `UIUserInterfaceStyle` 强制某个界面样式

---

## 8. 文案与语气

### 8.1 声音

- 简短、具体、不解释废话。
- 英文：sentence case（`Show completed tasks`），**不用** Title Case（除品牌名 Veyra）。
- 中文：不加句号、不用感叹号、不用"您"、不用"请"（除非是破坏性确认）。
- 不用幽默、不用拟人、不用 emoji。
- 错误信息必须包含**下一步**：不说 "Error"，说 "Couldn't save. Try again." / "保存失败，请重试。"（破坏性场景允许"请"）

### 8.2 示例对照

| 场景 | 英文 | 中文 |
|---|---|---|
| 删除确认标题 | Delete this task? | 删除这个任务？ |
| 删除确认正文 | This can't be undone. | 此操作无法撤销。 |
| 删除按钮 | Delete | 删除 |
| 取消 | Cancel | 取消 |
| 保存失败 | Couldn't save your changes. | 无法保存更改。 |
| 权限被拒 | Notifications are off. Turn them on in System Settings. | 通知已关闭，请在系统设置中开启。 |
| 空搜索 | No results for “work” | 没有找到“work” |
| 重复摘要 | Every 2 weeks on Mon and Wed, 12 times | 每 2 周的周一和周三，共 12 次 |

### 8.3 禁止

- 拼接句子：`"You have " + count + " tasks"`（中文语序会崩）
- 复数硬编码：`"task(s)"`
- 用 `String(format:)` 处理复数
- 把英文当 fallback 留在中文界面（见 §9.2）

---

## 9. 双语与本地化（M1.2 强制）

### 9.1 基本策略

| 项 | 规定 |
|---|---|
| 机制 | **String Catalog**（`Localizable.xcstrings`，Xcode 15+） |
| 源语言 | 英文（`CFBundleDevelopmentRegion = en`） |
| 支持语言 | `en`、`zh-Hans`，写入 `CFBundleLocalizations` |
| 覆盖率 | **100%**；不允许用户可见字符串缺失翻译 |
| 提交门槛 | 新增 UI 字符串的 PR 必须同时提交 en + zh-Hans 条目，缺一即 REJECT |
| 翻译质量 | zh-Hans 由 PM 人工审校，不接受机翻直出 |

### 9.2 硬规则（可被自动化检查）

| # | 规则 |
|---|---|
| L1 | 所有用户可见字符串必须来自 `String(localized:)`、`Text(LocalizedStringKey)` 或 `.xcstrings` key |
| L2 | 禁止在 `Veyra/` 下出现 `Text("Hello")` 这类**未进入 catalog 的裸英文字面量**（`Text("key")` 形式必须保证 key 已在 catalog 中） |
| L3 | 带参数的字符串必须用 `String(localized: "key", defaultValue: "...", comment: "...")` 或 catalog 的参数占位符，**禁止字符串拼接** |
| L4 | 复数必须用 catalog 的 plural variation（`%lld`），禁止 `"tasks(s)"` |
| L5 | 日期/时间禁止手写格式，必须用 `Date.FormatStyle` / `Date.RelativeFormatStyle` / `Text(date, style:)` |
| L6 | 数字禁止手写千分位，必须用 `.formatted()` / `FormatStyle` |
| L7 | 用户内容（任务标题、备注、标签名）**不本地化**，用 `Text(verbatim:)` |
| L8 | 禁止 `.uppercased()` / `.lowercased()` 用于 UI 展示（中文无大小写，且会破坏土耳其语等） |
| L9 | 禁止硬编码 `"AM"` / `"PM"` / `"Mon"` / `"Jan"` |
| L10 | 中文与英文之间在源字符串中保留一个半角空格 |

**自动化检查（建议进 CI）**：

```bash
# 1. 裸英文字面量（需人工复核白名单）
grep -rn 'Text("[A-Z]' --include=*.swift Veyra/ | grep -v 'Text(verbatim'
# 2. 禁用 API
grep -rn 'String(format:' --include=*.swift Veyra/
grep -rn '\.uppercased()' --include=*.swift Veyra/
# 3. 缺失翻译（Xcode 构建时会警告，也可用 xcstrings 工具导出）
```

### 9.3 日期、时间、数字

| 场景 | 实现 |
|---|---|
| 绝对日期 | `Text(date, style: .date)` 或 `date.formatted(date: .abbreviated, time: .omitted)` |
| 相对日期 | `date.formatted(.relative(presentation: .named))` → "yesterday" / "昨天" |
| 今天/明天 | `calendar.isDateInToday(_:)` / `isDateInTomorrow(_:)`，**不要**用相对格式反推 |
| 星期 | `calendar.veryShortWeekdaySymbols` / `shortWeekdaySymbols` |
| 月份标题 | `month.formatted(.dateTime.month(.wide).year())` |
| 时区 | 全部用 `Calendar.current` / `TimeZone.current`；测试注入固定 `Calendar` |
| 12/24 小时 | 跟随 `Locale`，不提供开关（系统设置足够） |
| 一周起始 | 跟随 `Locale.current.region`；设置里可覆盖（Saturday / Sunday / Monday） |
| 数字 | `count.formatted()` + `.monospacedDigit()` |

> **禁止**：`"\(month)月\(day)日"`、`"Jan \(day)"`、`String(format: "%02d", minute)`。

### 9.4 布局与文本长度

| 规则 | 说明 |
|---|---|
| 以英文为最长基准设计 | 中文字符数通常是英文的 30–50%，但单字更宽；**两种语言都必须不截断** |
| 按钮最小宽度 | 64pt，文字 `lineLimit(1)` + `.minimumScaleFactor(0.85)`（仅按钮） |
| 标题 | `lineLimit(2)`，不允许缩字号 |
| 固定宽度标签 | 最大 96pt；超过则改用 `LabeledContent`（自动两列） |
| 详情字段标签列 | 固定 88pt，中文 4 字以内可容纳 |
| 测试字号 | 在 `zh-Hans` + `xLarge` 下截图验证 |

### 9.5 中文排版细则

| 规则 | 说明 |
|---|---|
| 行高 | 正文 1.46（13/19），标题 1.30（15/20），说明 1.36（11/15） |
| 字距 | 中文一律 0；`tracking` 只用于英文 `overline` |
| 字重 | 正文 regular / medium；标题 semibold；禁止 bold 正文 |
| 标点 | 全角，行首禁则由系统处理，不手动换行 |
| 中英混排 | 半角空格分隔："按 ⌘N 新建"、"导出 JSON" |
| 数字与量词 | "3 个任务"、"12 次"、"2 小时"，数字后加空格 |
| 术语 | 见 §9.8 对照表，**不要**一次译成"清单"一次译成"项目" |
| 禁用 | 逐字换行、竖排、手写注音 |

### 9.6 语言切换

**M1.2 采用方案：跟随系统语言；显式覆盖需重启。**

| 设置项 | 行为 |
|---|---|
| `System` | 跟随 macOS（`Locale.current`），切换系统语言后自动 relaunch 生效 |
| `English` | `UserDefaults.standard.set(["en"], forKey: "AppleLanguages")` + 提示重启 |
| `简体中文` | `UserDefaults.standard.set(["zh-Hans"], forKey: "AppleLanguages")` + 提示重启 |

**为什么不做运行时切换**：

1. `.commands` 里的菜单项在 App 启动时构建，运行时改 `.environment(\.locale)` 不会重建菜单。
2. `NSWindow` 标题、`NSAlert` 按钮、`NSOpenPanel` 标题由 AppKit 解析，不响应 SwiftUI 环境。
3. `String(localized:)` 默认走 `Bundle.main` 的 `preferredLocalizations`，运行时改 `AppleLanguages` 不会立即生效。

**允许的折中**：M2 若要运行时切换，需 `Bundle` swizzle + 重建 `WindowGroup`，风险高、收益低，暂不做。

### 9.7 测试钩子

```swift
// UI 测试启动参数（不需要重启）
app.launchArguments = [
    "-AppleLanguages", "(zh-Hans)",
    "-AppleLocale", "zh_CN",
    "-resetStore",
    "-uitest"
]
```

| 钩子 | 用途 |
|---|---|
| `-AppleLanguages (zh-Hans)` | 强制简体中文 |
| `-AppleLocale zh_CN` | 强制区域（日期/数字格式） |
| `-AppleLanguages (en)` | 强制英文 |
| `-resetStore` | 空库启动 |
| `-uitest` | 关闭动画、固定 seed |

### 9.8 关键术语对照表（必须遵守）

| English | 简体中文 | 备注 |
|---|---|---|
| Inbox | 收件箱 | |
| Today | 今天 | |
| Next 7 Days | 未来 7 天 | |
| All Tasks | 全部任务 | |
| Completed | 已完成 | |
| Project / List | 清单 | 统一译"清单"，不译"项目"（避免与项目管理混淆） |
| Tag | 标签 | |
| Subtask | 子任务 | |
| Repeat / Recurrence | 重复 | |
| Priority | 优先级 | |
| High / Medium / Low | 高 / 中 / 低 | |
| Due date | 截止日期 | |
| Start date | 开始日期 | |
| All-day | 全天 | |
| Pinned | 置顶 | |
| Show Completed | 显示已完成 | |
| Original date | 原日期 | repeatFrom = 0 |
| Completion date | 完成日期 | repeatFrom = 1 |
| Calendar default | 日历默认 | repeatFrom = 2 |
| Never / On date / After | 永不 / 指定日期 / 按次数 | |
| Smart List | 智能清单 | |
| Backup | 备份 | |
| Export / Import | 导出 / 导入 | |
| Settings | 设置 | |
| Appearance | 外观 | |
| Language | 语言 | |
| Notifications | 通知 | |
| Data | 数据 | |
| Reset All Data | 抹掉所有数据 | 与 macOS 术语一致 |
| Delete / Remove | 删除 / 移除 | |
| Overdue | 已逾期 | |
| Tomorrow | 明天 | |

### 9.9 常见错误（评审时直接打回）

| 错误 | 正确做法 |
|---|---|
| `Text("Hello, \(name)")` 用于句子 | `String(localized: "greeting", defaultValue: "Hello, \(name)")` |
| `"\(count) tasks"` | catalog 里配 `one`/`other` 复数 |
| `String(format: "共 %d 个", n)` | `String(localized: "task.count", defaultValue: "\(n) tasks")` |
| `Text(date.formatted(.dateTime.year().month().day()))` 手拼 | `Text(date, style: .date)` |
| `Text(task.title)` 本地化 | 用户内容用 `Text(verbatim: task.title)` |
| `"周\(weekday)"` 拼接 | `calendar.shortWeekdaySymbols[i]` |
| 中文界面出现 "Today" | 缺失翻译，REJECT |

---

## 10. 可访问性清单

> 每条都有 ID，Testing 直接引用。全部为 **M1.2 必过**。

### 10.1 标签与标识符

| ID | 要求 |
|---|---|
| A11Y-01 | 所有交互控件有 `.accessibilityLabel`；装饰性图标 `.accessibilityHidden(true)` |
| A11Y-02 | 关键控件有稳定 `accessibilityIdentifier`（清单见下） |
| A11Y-03 | 任务行 `.accessibilityElement(children: .contain)`，容器 label = 标题，value = 元信息摘要 |
| A11Y-04 | 行内标题 `Text` 必须 `.accessibilityHidden(true)`，避免重复朗读 |
| A11Y-05 | checkbox 是独立可点元素，不被行容器合并 |
| A11Y-06 | 分组标题 `.accessibilityAddTraits(.isHeader)` |
| A11Y-07 | 选中态 `.accessibilityAddTraits(.isSelected)` |
| A11Y-08 | 图片/符号按钮不能只有图标，必须有 label |

**Identifier 清单**（扩展 `ARCHITECTURE.md` §7.6）：

```
sidebar.inbox / sidebar.today / sidebar.upcoming / sidebar.all / sidebar.completed
sidebar.project.<uuid> / sidebar.tag.<uuid>
sidebar.addProject / sidebar.addTag / sidebar.showCompleted
task.row.<uuid> / task.complete.<uuid> / task.title.<uuid>
detail.title / detail.notes / detail.dueToggle / detail.duePicker / detail.startDateToggle
detail.priority.<0-3> / detail.projectPicker / detail.addTag
detail.repeat.frequency / detail.repeat.interval / detail.repeat.weekday.<1-7>
detail.repeat.monthday.<n> / detail.repeat.endMode / detail.repeat.until
detail.repeat.count / detail.repeat.repeatFrom / detail.repeat.summary
detail.addSubtask / detail.subtask.<uuid> / detail.menu / detail.delete
quickadd.title / quickadd.dueChip / quickadd.priorityChip / quickadd.projectChip
quickadd.allDay / quickadd.repeatChip / quickadd.submit / quickadd.cancel
calendar.grid / calendar.day.<yyyy-MM-dd> / calendar.task.<uuid> / calendar.todayButton
calendar.prevMonth / calendar.nextMonth / calendar.more.<yyyy-MM-dd>
search.field / sort.menu / sort.direction / showCompleted.toggle
settings.tab.general / settings.tab.notifications / settings.tab.data / settings.tab.about
settings.language / settings.appearance / settings.firstWeekday / settings.exportJSON
settings.importJSON / settings.resetData
```

### 10.2 键盘

| ID | 要求 |
|---|---|
| A11Y-09 | `Tab` 能到达每个交互控件，顺序与视觉一致 |
| A11Y-10 | `↑↓` 在列表移动，`Space` 完成，`Enter` 打开详情 |
| A11Y-11 | `Esc` 关闭任何弹层/清除选择，永不陷入键盘陷阱 |
| A11Y-12 | 焦点环 2pt 可见，未被 `.focusEffectDisabled()` 关闭（装饰元素除外） |
| A11Y-13 | 删除后焦点落到下一行；列表空时落到侧边栏 |
| A11Y-14 | 所有快捷键在 Help 菜单可见，与实际注册一致 |

### 10.3 对比度与色彩

| ID | 要求 |
|---|---|
| A11Y-15 | 正文 ≥ 4.5:1；大字（≥18pt 或 14pt bold）≥ 3:1 |
| A11Y-16 | UI 组件（图标、边框、焦点环）≥ 3:1 |
| A11Y-17 | 信息不只靠颜色表达：优先级有符号、状态有文字 |
| A11Y-18 | 深色模式下重新验证 15–17（不是浅色自动继承） |
| A11Y-19 | `textTertiary` 不用于任何正文/日期/标签文字 |

### 10.4 系统辅助功能

| ID | 要求 |
|---|---|
| A11Y-20 | Reduce Motion：所有位移/缩放降级为 crossfade |
| A11Y-21 | Reduce Transparency：材质替换为不透明 |
| A11Y-22 | Increase Contrast：分隔线仍可见（`separatorStrong`） |
| A11Y-23 | Dynamic Type `xLarge`：标题不截断、按钮不溢出 |
| A11Y-24 | VoiceOver 全流程（新建→完成→删除）可通过 |

### 10.5 命中区域

| ID | 要求 |
|---|---|
| A11Y-25 | 最小命中区域 28×28；主操作 ≥ 32×32 |
| A11Y-26 | 行内多个可点元素之间至少 8pt 间距 |

### 10.6 播报

| ID | 要求 |
|---|---|
| A11Y-27 | 完成任务后播报 "Completed" + 下一实例信息（`NSAccessibility.post(.announcementRequested)`） |
| A11Y-28 | 播报文案走本地化 |

---

## 11. Clean-room 边界（不得复制 TickTick）

### 11.1 允许

| 允许 | 说明 |
|---|---|
| 参考**公开可见的行为** | 例如 "repeat from completion date" 的语义、智能清单的定义、完成重复任务生成下一次 |
| 参考公开的文件格式 | CSV / iCal / JSON 的字段语义 |
| 遵循 Apple HIG | 三栏布局、`NavigationSplitView`、系统材质、SF Symbols |
| 阅读 REA 的**高层笔记** | `docs/reverse-engineering/*.md`（只记录行为，不含代码） |

### 11.2 禁止

| 禁止 | 检查方式 |
|---|---|
| 复制 `.nib` / `.car` / `.png` / `.pdf` / 字体 | `find . -name "*.car" -o -name "*.nib"` |
| 复制字符串表（含中文文案） | `grep -ri -e 滴答清单 -e dida365 -e ticktick` |
| 复制图标/插画/启动图 | 资产目录审计 |
| 在 Swift 里出现 `TT*` 类名 | `grep -rn "TT[A-Z]" Veyra/` |
| 复制配色值 | 设计令牌必须来自本文档，不得从二进制提取 |
| 复制布局像素 | 允许"侧边栏+列表+详情"这种通用 IA，不允许逐像素还原 |
| 使用 TickTick 商标/图标作为 Veyra 的图标 | 发布前审计 |

### 11.3 命名规则

- Swift 类型名前缀用 `Veyra` / 领域名（`TaskItem`、`RecurrenceRule`），**禁止** `TTTask`、`TickTickTask`、`DidaTask`。
- 用户可见文案不得出现竞品名。
- 仓库中不保留任何从二进制提取的原始资产；REA 原始输出留在 git-ignored 的 `docs/reverse-engineering/raw/`。

### 11.4 审计命令（发布前必跑）

```bash
# 商标
grep -rni "ticktick\|dida365\|滴答清单" --include=*.swift --include=*.strings --include=*.xcstrings . && echo "FAIL"
# 资产
find . -name "*.car" -o -name "*.nib" | grep -v "\.build" && echo "FAIL"
# 类名
grep -rn "class TT\|struct TT\|enum TT" --include=*.swift . && echo "FAIL"
# 网络
grep -rn "URLSession\|URLRequest\|alamofire" --include=*.swift Veyra/ && echo "REVIEW"
```

---

## 12. 验收检查点（给 Testing）

> Testing 按 ID 逐条判定，与 `TESTING.md` §3.10 / §3.11 完全对应。任何一条 P0 级失败即 REJECT。

### 12.1 视觉层级（D-01 ~ D-08）

| ID | 检查项 | 方法 |
|---|---|---|
| D-01 | 静止状态的列表没有卡片/色块，只有文字与细线 | 截图 |
| D-02 | 每行最多 2 行标题、最多 3 个 chip，其余折叠 `+N` | 构造 5 标签任务 |
| D-03 | 全应用只有一种强调色（靛蓝），语义色仅用于优先级/状态 | 色彩取样 |
| D-04 | 所有圆角来自 §2.8 的令牌（4/6/7/8/10/16/20/999） | 代码审查 |
| D-05 | 代码中无 `Color.red` / 硬编码 hex / 魔法数字 | `grep -rnE -e "Color\(red:" -e "#[0-9A-Fa-f]{6}" Veyra/` |
| D-06 | 标题/正文/说明字重与字号符合 §2.6 | 截图 + 代码审查 |
| D-07 | 图标统一 13–14pt，颜色 `textSecondary`，选中才变 accent | 截图 |
| D-08 | 破坏性操作不在主层级，均需二次确认 | 走查 |

### 12.2 深色模式（D-09 ~ D-14）

| ID | 检查项 | 方法 |
|---|---|---|
| D-09 | 无纯黑背景、无纯白文字 | 取样 |
| D-10 | 层次靠色阶 + 描边，无浅色阴影残留 | 截图对比 |
| D-11 | 强调色文字用 `#8B8BF0`，填充用 `#5F5FDA` | 取样 |
| D-12 | 语义色使用 dark 变体 | 取样 |
| D-13 | 切换外观无需重启，全部界面正确重绘 | 切换 System Appearance |
| D-14 | Increase Contrast 下分隔线仍可见 | 系统设置开启 |

### 12.3 键盘（D-15 ~ D-22）

| ID | 检查项 | 方法 |
|---|---|---|
| D-15 | 全部快捷键生效（`⌘N` / `⌘⇧N` / `⌘F` / `⌘1–5` / `Space` / `⌘⌫` / `⌘⇧H` / `⌥⌘S` / `⌘⇧I` / `⇧⌘C` / `⌘,`） | 逐个触发 |
| D-16 | 快捷键与 Help 菜单一致 | 对照 |
| D-17 | 焦点环 2pt 可见，未被关闭 | 截图 |
| D-18 | 删除后焦点落到下一行；空列表落到侧边栏 | 键盘走查 |
| D-19 | `Esc` 关闭任何弹层，无键盘陷阱 | 走查 |
| D-20 | `Tab` 顺序与视觉顺序一致 | 走查 |
| D-21 | 列表内 `↑↓` 移动不跳出行 | 走查 |
| D-22 | Quick Add 内 `Enter` / `⌘Enter` / `Esc` / `Tab` 行为正确 | 逐个触发 |

### 12.4 空状态（D-23 ~ D-26）

| ID | 检查项 |
|---|---|
| D-23 | 9 个空视图全部有内容（符号/标题/说明/动作） |
| D-24 | 空状态文案与 §4.9 一致（含中文） |
| D-25 | 空状态动作可用且有 label |
| D-26 | 空状态在窄窗口（900×560）下不溢出 |

### 12.5 悬停与选中（D-27 ~ D-30）

| ID | 检查项 |
|---|---|
| D-27 | 行 hover 出现 `hoverFill` 圆角底色 |
| D-28 | 选中行 `accentTint` + 标题 `.medium`，且与系统高亮不叠加 |
| D-29 | 侧边栏选中态图标/文字变 accent |
| D-30 | hover 不引起布局位移（无 1px 抖动） |

### 12.6 动效（D-31 ~ D-34）

| ID | 检查项 |
|---|---|
| D-31 | 无自动播放/循环动画 |
| D-32 | Reduce Motion 下降级为 crossfade |
| D-33 | Reduce Transparency 下材质替换为不透明 |
| D-34 | 交互动画 ≤ 0.4s，符合令牌 |

### 12.7 组件一致性（D-35 ~ D-38）

| ID | 检查项 |
|---|---|
| D-35 | `SidebarRow` / `SectionHeader` / `TaskRow` / `CheckboxButton` / `PriorityIndicator` / `TagPill` / `EmptyStateView` / `WeekdayPicker` 全部存在且被使用 |
| D-36 | 不存在重复实现（同一控件在两个页面各写一份） |
| D-37 | 组件在 Light/Dark 下均正确 |
| D-38 | 组件在 `xLarge` 字号下不溢出 |

### 12.8 可访问性（A11Y-01 ~ A11Y-28）

见第 10 章，全部必过。Testing 用 Accessibility Inspector + XCUITest + 人工 VoiceOver 三种方式验证。

### 12.9 双语（L-01 ~ L-28）

见 `TESTING.md` §3.11。要点：100% 覆盖、无英文泄漏、无截断、日期/复数正确、语言设置可用。

---

## 13. 路线图

| 阶段 | 内容 |
|---|---|
| **M1.2（本次）** | 令牌落地、侧边栏/列表/详情/日历/Quick Add/设置重做、Completed 视图、重复编辑器补全、双语、空状态、可访问性 |
| M2 | Compact 密度、周视图、拖拽、菜单栏、运行时语言切换评估、快捷键速查面板、动画打磨 |
| 不做 | 插画型空状态、自定义 checkbox 资源、彩色 emoji 图标、玻璃拟态堆叠 |
