# Veyra 多 Agent 协作流程

| 项目 | 内容 |
|---|---|
| 文档版本 | 0.1.0 |
| 日期 | 2026-11-28 |
| 状态 | M1 执行版 |
| 适用 | PM / Coding / Testing 三个角色 |
| 仓库 | https://github.com/paidaxing326/Veyra |

> 本文档定义“谁做什么、怎么交接、失败怎么办”。它不定义产品功能（见 `PRD.md`）、技术设计（见 `ARCHITECTURE.md`）或测试细则（见 `TESTING.md`）。

---

## 1. 角色与职责

### 1.1 PM（产品/项目管理）

**负责**：

- 产品愿景、范围、优先级、里程碑。
- `docs/product/PRD.md`、`docs/design/ARCHITECTURE.md`、`docs/engineering/TESTING.md`、`docs/engineering/AGENT_WORKFLOW.md`。
- 用户故事与验收标准（AC）。
- 需求变更评估、范围仲裁、缺陷优先级。
- PR 的范围复核；在 Testing 通过后批准合并。
- 发布决策、release notes、对外沟通。
- clean-room 边界的最终解释（必要时咨询律师）。

**不负责**：

- 不写 Swift 代码。
- 不直接修改 `Veyra/`、`VeyraTests/`、`project.yml`。
- 不代替 Testing 做验收判定。
- 不跳过 Testing 直接合并功能代码。

**PM 的交付物**：

- PRD（含 P0/P1/P2、AC、里程碑、指标）。
- 架构文档（与 Coding 协作，但 PM 定稿）。
- 测试策略与验收门禁。
- 每个迭代的范围说明和变更记录。
- M1/M2 验收签署。

### 1.2 Coding（开发）

**负责**：

- `Veyra/` 下的 Swift/SwiftUI/AppKit 代码。
- `VeyraTests/` 下的单元测试、持久化测试、集成测试。
- `project.yml`、`Makefile`、`README.md` 的技术部分（需 PM 确认范围）。
- 在 feature 分支上实现故事，提交 PR。
- 修复 Testing 发现的缺陷。
- 提供测试证据、截图/录屏、迁移说明。
- 保证代码符合架构约束和 clean-room 边界。

**不负责**：

- 不修改 `docs/product/PRD.md` 的 AC；有异议走变更请求。
- 不修改 `docs/acceptance/`。
- 不自己批准自己的 PR。
- 不把 TickTick 的代码/资产/字符串带入仓库。
- 不在 main 上直接开发。

**Coding 的交付物**：

- 可编译、可测试的代码。
- 单元/持久化测试。
- PR 描述、测试证据、截图。
- 修复说明和根因分析。

### 1.3 Testing（测试/验收）

**负责**：

- `VeyraTests/Acceptance/` 下的验收测试。
- `VeyraUITests/` 下的 UI 测试。
- `docs/acceptance/TEST_REPORT.md`（当前轮次）与 `docs/acceptance/`（按 PR 归档）下的测试报告。
- 独立构建、测试、逐条验证 AC。
- 探索性测试、性能测试、回归测试。
- 判定 PASS / PASS WITH NOTES / REJECT。
- 提出缺陷、跟踪修复、重测。
- clean-room 审计的技术检查。

**不负责**：

- 不修改产品代码（`Veyra/`）。
- 不修改 PRD/架构文档。
- 不为了“让测试过”而降低标准。
- 不代替 PM 做范围决策。
- 不在 Coding 的工作区里测试；必须 clean checkout。

**Testing 的交付物**：

- 验收测试代码。
- 测试报告（含 AC 逐条结果、证据、缺陷）。
- REJECT/FIX 评论。
- 性能基线、clean-room 检查结果。
- M1/M2 测试签署。

### 1.4 RACI

| 活动 | PM | Coding | Testing |
|---|---|---|---|
| 产品范围/优先级 | **A/R** | C | C |
| 用户故事/AC | **A/R** | C | C |
| 架构设计 | **A** | R | C |
| 代码实现 | I | **A/R** | C |
| 单元/持久化测试 | I | **A/R** | C |
| 验收测试 | I | C | **A/R** |
| 测试报告 | I | C | **A/R** |
| PR 范围复核 | **A/R** | C | C |
| 合并批准 | **A/R** | I | C |
| 缺陷修复 | I | **A/R** | C |
| 缺陷验收 | I | C | **A/R** |
| 发布决策 | **A/R** | C | C |
| Clean-room 审计 | **A** | R | R |

> A=最终负责，R=执行，C= consulted，I= informed。

---

## 2. 分支与 PR 流程

### 2.1 分支命名

| 类型 | 格式 | 示例 |
|---|---|---|
| 功能 | `feature/<故事ID>-<短名>` | `feature/P0-03-recurring-completion` |
| 缺陷 | `fix/<DEF编号>-<短名>` | `fix/DEF-012-delete-crash` |
| 文档 | `docs/<主题>` | `docs/prd-m1` |
| 发布 | `release/<版本>` | `release/v0.1.0` |
| 热修 | `hotfix/<版本>-<短名>` | `hotfix/v0.1.1-delete-crash` |

### 2.2 提交规范

使用 Conventional Commits：

```
feat(task): add recurring completion
fix(recurrence): clamp until to end of day
test(recurrence): add DST matrix
docs(prd): clarify P0 scope
chore(build): update xcodegen
refactor(persistence): extract task store
```

- 一个 commit 只做一件事。
- 标题 ≤ 72 字符。
- body 说明为什么，而不是改了什么。
- 不在 commit message 里放 TickTick 的字符串/资产。

### 2.3 PR 规则

- **一个 PR 只做一个故事或一个缺陷**；避免“大爆炸”。
- 改动行数建议 < 400；超出必须拆分或说明。
- PR 标题格式：`<type>(<scope>): <summary>`。
- PR 必须使用模板（见第 8 节）。
- PR 必须关联故事 ID / Issue。
- UI 变更必须附截图/录屏。
- schema 变更必须附迁移说明。
- 新逻辑必须有测试。
- PR 在自测完成前保持 Draft；Ready 后打 `needs-testing`。

### 2.4 标签

| 标签 | 含义 |
|---|---|
| `P0` / `P1` / `P2` | 优先级 |
| `needs-work` | 退回 Coding，未达测试入口 |
| `needs-testing` | 已 Ready，等待 Testing |
| `testing-in-progress` | Testing 正在验收 |
| `testing-passed` | Testing 通过 |
| `rejected` | Testing 拒绝 |
| `needs-pm` | 等待 PM 范围/合并决策 |
| `schema-change` | 涉及数据模型迁移 |
| `ui-change` | 涉及界面 |
| `clean-room-check` | 需要 clean-room 复核 |

### 2.5 流程图

```
PM: 写故事/AC → 放入 Ready
        │
        ▼
Coding: 从 main 拉 feature 分支 → 实现 → 自测 → 提 PR（Draft）
        │
        ▼
Coding: 自测清单完成 → Ready for review → 打 needs-testing
        │
        ▼
Testing: clean checkout → build/test → 逐条 AC → 探索/性能/clean-room
        │
        ├─ PASS → 测试报告 → 打 testing-passed → PM 复核 → merge
        ├─ PASS WITH NOTES → merge + follow-up issue
        └─ REJECT → 评论 + rejected → Coding 修复 → 同一 PR → retest
```

### 2.6 合并规则

- 只有 PM（或仓库 owner）可以合并。
- 合并前必须满足：
  - CI 全绿。
  - Testing 标签 `testing-passed`。
  - 测试报告存在。
  - 无未关闭的 P0/P1 缺陷。
  - PM 范围复核通过。
- 使用 squash merge 或 rebase merge（团队统一；建议 squash）。
- 合并后删除 feature 分支。
- 不允许 force push 到 main。
- 热修也必须走 PR + Testing 快速验收。

### 2.7 发布流程

```
PM: 确认 M1 退出标准 → 创建 release/v0.1.0
Coding: bump 版本号/构建号 → PR
Testing: 全量回归 + 性能 + 崩溃 + clean-room
PM: Go/No-Go → 合并 → tag v0.1.0 → GitHub Release
Coding: 签名/公证/上传
PM: release notes
```

---

## 3. 工作节奏

### 3.1 迭代

- 建议迭代长度：1 周（可调整）。
- 每个迭代开始：PM 确认本迭代 P0 故事和验收标准。
- 每个迭代结束：Coding 演示，Testing 出报告，PM 签署。
- 不在文档中写死日期；用迭代编号（S1、S2…）。

### 3.2 每日异步同步

每个角色在 GitHub Issue/PR 中更新：

**PM**：

- 当前迭代范围。
- 阻塞/决策。
- 优先级变化。

**Coding**：

- 正在做的故事/PR。
- 阻塞。
- 预计提测时间。

**Testing**：

- 正在测的 PR。
- 发现的缺陷。
- 等待重测的 PR。

### 3.3 会议

- 默认异步；只在以下情况开会：
  - 范围争议。
  - 架构决策。
  - 连续 3 次 REJECT。
  - 发布 Go/No-Go。
- 会议不超过 30 分钟；必须有决策记录。

---

## 4. 需求变更

### 4.1 变更请求

在 GitHub Issue 中使用 `change request` 模板：

```markdown
### 变更请求
- 故事 ID：
- 当前行为：
- 期望行为：
- 原因：
- 影响：范围/工期/测试/数据
- 替代方案：
- 优先级：
```

### 4.2 评估

- PM 评估产品价值/范围。
- Coding 评估技术成本/风险。
- Testing 评估测试影响。
- 三者一致后执行；否则保持原范围。

### 4.3 P0 冻结

- M1.1 开始后，新增 P0 必须走变更请求。
- 无法在 M1 完成的 P0，优先降级为 P1，而不是牺牲质量。
- 任何范围变化都要更新 PRD 和测试矩阵。

---

## 5. 失败上报与重测

### 5.1 Testing 的 REJECT 评论模板

```markdown
## VERDICT: REJECT

- PR：#123
- 故事：P0-03 完成与重复推进
- Commit：<sha>
- 环境：macOS 15.x, Xcode 26.x
- 测试时间：2026-11-28 15:00

### 失败的 AC
| AC | 描述 | 结果 |
|---|---|---|
| P0-03.2 | 完成重复任务生成新实例 | FAIL |
| P0-03.7 | count 达上限后不再生成 | FAIL |

### 复现步骤
1. 创建每日重复任务，due=今天。
2. 点击完成。
3. 观察 Completed 和列表。

### 期望
原任务进 Completed；新任务 due=明天；count=3 时第 3 次后不再生成。

### 实际
原任务完成，但没有新任务；count 仍返回 3 条。

### 证据
- 截图：...
- 日志：...
- xcresult：...

### 严重级
S1

### Clean-room
PASS / FAIL（说明）

### 重测范围
- P0-03 全部 AC
- RecurrenceTests 全量
- TaskCompletionUITests

### 阻塞问题
无 / 有（说明）
```

### 5.2 Coding 的 FIX 评论模板

```markdown
## FIX: #123

- 根因：`toggleCompletion` 只写 `completedAt`，没有调用 `nextOccurrence`。
- 改动：
  - 新增 `RecurrenceService.complete(task:at:)`
  - 新增 `seriesID` / `occurrenceIndex`
  - 生成新实例并复制子任务
- 新增测试：
  - `TaskCompletionTests.testDailyCompletionCreatesNext`
  - `RecurrenceTests.testCountFromSeriesAnchor`
- 自测：
  - `make build` PASS
  - `make test` PASS (48 tests)
- 请求重测：P0-03 全部 AC + RecurrenceTests 全量 + TaskCompletionUITests
```

### 5.3 重测规则

- 同一 PR、同一分支；除非范围变更，否则不开新 PR。
- Testing 必须 clean checkout 最新 commit。
- 先复现原缺陷，再验证修复，再跑全量回归。
- 原缺陷的测试必须保留，防止回归。
- 同一 PR 最多 3 次 REJECT；第 3 次后 PM 介入：
  - 继续修（给时间/资源）。
  - 降级到 P1（改 PRD）。
  - 回滚（撤销 PR）。
- 不允许 Testing 和 Coding 私下“口头通过”；所有结论留在 PR。

### 5.4 缺陷优先级

| 级别 | 定义 | 响应 |
|---|---|---|
| S0 | 数据丢失/启动崩溃/隐私 | 立即，阻塞一切 |
| S1 | P0 不可用，无 workaround | 1 个工作日 |
| S2 | P0 有 workaround / P1 坏 | 3 个工作日 |
| S3 | 轻微功能/文案 | 下一迭代 |
| S4 | 外观/偏好 | 排期 |

### 5.5 Flaky 测试

- 连续 3 次失败 1 次 → 标记 flaky，开 issue。
- Flaky 测试不能作为通过依据；必须修复或隔离。
- 隔离的测试要在 CI 中单独列出，不能静默跳过。
- 修复期限：2 个迭代内。

---

## 6. Definition of Ready / Done

### 6.1 Definition of Ready（故事可开发）

- [ ] 故事有明确用户价值。
- [ ] 有可观察、可测试的 AC。
- [ ] 有原型/线框（UI 故事）。
- [ ] 有技术方案/影响范围（复杂故事）。
- [ ] 有测试要点。
- [ ] 没有未解决的依赖/阻塞。
- [ ] PM 已排优先级。

### 6.2 Definition of Done（PR 可合并）

**Coding**：

- [ ] 代码完成，无半成品。
- [ ] 单元/持久化测试覆盖新逻辑。
- [ ] `make build` / `make test` 全绿。
- [ ] UI 变更有截图/录屏。
- [ ] Accessibility identifiers 已加。
- [ ] Schema 变更有迁移说明。
- [ ] 无调试代码/`TODO`/`fatalError`。
- [ ] PR 描述完整，关联故事 ID。

**Testing**：

- [ ] 独立 build/test 通过。
- [ ] 所有 P0 AC 逐条通过。
- [ ] 无 P0/P1 缺陷。
- [ ] 性能达标。
- [ ] Clean-room 通过。
- [ ] 可访问性基础通过。
- [ ] 测试报告已写。

**PM**：

- [ ] 范围符合 PRD。
- [ ] 文档已更新。
- [ ] 变更记录/ADR 已写。
- [ ] 测试报告已审阅。
- [ ] 批准合并。

### 6.3 “完成”的三个层次

1. **Coding Done**：代码写完、自测过。
2. **Testing Accepted**：独立验收通过。
3. **PM Approved**：范围/质量/发布门槛满足。

只有第 3 层才算真正完成。

---

## 7. Clean-room 规则（必须遵守）

### 7.1 什么可以做

- 参考 TickTick 的**用户可见行为**：视图结构、交互流程、重复语义、筛选维度。
- 参考**公开文档**：TickTick Open API、RFC 5545、公开的日期算法。
- 记录**高层行为笔记**：有哪些能力、边界情况、屏幕结构。
- 使用**公开算法**：RRULE、农历、节假日（需注明来源/许可证）。
- 自己命名、自己设计 UI、自己写代码。
- 使用 REA 的静态分析结果来理解“有哪些模块/能力”。

### 7.2 什么不能做

- **不能复制代码**：反编译、汇编、伪代码、源码。
- **不能复制字符串**：UI 文案、提示、错误信息、本地化表。
- **不能复制资产**：图标、字体、颜色、nib、asset catalog、音效。
- **不能复制私有格式**：数据库 schema、同步协议、API endpoint。
- **不能使用商标**：TickTick、滴答清单、Dida365 不能出现在产品名、Bundle ID、图标、关键词、UI。
- **不能提交 REA 原始 JSON**：`docs/reverse-engineering/raw/` 已 git-ignore；不要 `git add -f`。
- **不能把符号名当 API 抄**：`TTRecurrenceKit`、`TickRRule` 等只用于理解，不进入代码。
- **不能在 fixture/测试里放 TickTick 字符串**。

### 7.3 REA 证据处理

| 文件 | 是否提交 | 说明 |
|---|---|---|
| `docs/reverse-engineering/raw/*.json` | 否 | git-ignored；本地保留 |
| `docs/reverse-engineering/schema.md` | 是 | 高层字段表；不含代码 |
| `docs/reverse-engineering/symbols.md` | 是 | 高层 API 索引；不含实现 |
| `docs/design/REVERSE_ENGINEERING.md` | 是 | 分析笔记；明确 clean-room |
| 反编译代码/伪代码 | 否 | 不进入仓库 |
| TickTick 资产 | 否 | 不进入仓库 |

### 7.4 命名规则

- 产品名：Veyra。
- Bundle ID：`com.veyra.app`。
- 代码符号：`Veyra...` / `Task...` / `Recurrence...`，不用 `TT...`。
- 数据库表/列：用自己的命名（`task`、`due_date`），不用 `ZTTTASK`。
- UI 文案：自己写，不逐字翻译 TickTick。

### 7.5 审计

发布前必须执行：

```bash
# 商标/字符串
grep -RniE "ticktick|dida365|滴答清单" \
  --exclude-dir=.git --exclude-dir=.build --exclude-dir=.tools .

# 网络
grep -RniE "URLSession|URLRequest|NWConnection|Alamofire" Veyra/

# 资产
find Veyra/Resources -type f | sort

# 依赖
# 检查 project.yml / Package.resolved 的第三方依赖
```

- 结果写入 `docs/engineering/CLEAN_ROOM_AUDIT.md`（建议新增）。
- 任何不确定的相似性，默认删除/重写。
- 公开发布前咨询律师；本文档不构成法律意见。

> **诚实说明**：这里的“clean-room”是工程意义上的“不复制代码/资产/字符串”，不是严格法律意义上的 clean-room（隔离团队、独立实现）。Veyra 目前是行为参考型重实现；发布前应做法律审查。

---

## 8. 模板

### 8.1 PR 模板

```markdown
## Summary
<!-- 做了什么，为什么 -->

## Story / Issue
<!-- P0-xx / DEF-xxx -->

## Changes
- ...

## Test Evidence
- [ ] `make build` PASS
- [ ] `make test` PASS (xx tests)
- [ ] UI tests PASS (xx tests)

## Screenshots / Recording
<!-- UI 变更必须 -->

## Migration
<!-- schema 变更必须；否则写 N/A -->

## Accessibility
<!-- 新增/修改控件 -->

## Self-Check
- [ ] 无调试代码/TODO/fatalError
- [ ] 无 TickTick 资产/字符串
- [ ] 无网络请求
- [ ] 测试覆盖新逻辑

## Rollback
<!-- 如何回滚 -->
```

### 8.2 Issue 模板

```markdown
## 背景
## 目标
## 验收标准
- [ ] ...
## 技术备注
## 优先级
## 关联
```

### 8.3 变更请求模板

见 4.1。

### 8.4 ADR 模板

```markdown
# ADR-xxx: <决策>

- 日期：
- 状态：提议 / 接受 / 废弃
- 背景：
- 决策：
- 备选方案：
- 影响：
- 复审时点：
```

---

## 9. 文档与决策记录

### 9.1 文档地图

| 文档 | Owner | 内容 |
|---|---|---|
| `docs/product/PRD.md` | PM | 愿景、范围、故事、AC、里程碑、指标 |
| `docs/design/ARCHITECTURE.md` | PM + Coding | 分层、数据模型、重复、UI、持久化 |
| `docs/engineering/TESTING.md` | PM + Testing | 测试分层、门禁、DoD、拒绝标准 |
| `docs/engineering/AGENT_WORKFLOW.md` | PM | 角色、流程、失败处理、clean-room |
| `docs/design/REVERSE_ENGINEERING.md` | PM/Coding | REA 分析笔记 |
| `docs/product/DECISIONS.md`（建议） | PM | ADR |
| `docs/acceptance/` | Testing | 每个 PR 的验收报告 |
| `docs/acceptance/TEST_REPORT.md` | Testing | 当前轮次的验收报告（REJECT 基线） |
| `tools/rea-analysis.sh` | PM/Coding | REA 静态分析脚本（只产出证据，不产出代码） |
| `docs/engineering/CLEAN_ROOM_AUDIT.md`（建议） | PM + Testing | 发布前审计 |

### 9.2 决策记录

- 所有范围/架构/流程决策写 ADR。
- ADR 编号：`ADR-001`、`ADR-002`…
- ADR 一旦接受，修改需新 ADR 或显式废弃。
- PRD 引用 ADR，避免“口头决定”。

### 9.3 变更日志

- PRD/ARCH/TESTING 顶部有版本号和日期。
- 每次重大修改在文档末尾加“变更记录”。
- 发布时打 tag。

---

## 10. 沟通与工具

### 10.1 工具

| 工具 | 用途 |
|---|---|
| GitHub Issues | 待办、缺陷、变更请求 |
| GitHub Projects | 看板：Backlog / Ready / In Progress / Needs Testing / Done |
| GitHub PR | 代码审查、验收、缺陷跟踪 |
| GitHub Actions | CI |
| GitHub Releases | 发布 |
| 本地 `make` | build/test |
| `docs/` | 长期文档 |

### 10.2 看板列

| 列 | 含义 |
|---|---|
| Backlog | 未排期 |
| Ready | 有 AC、可开发 |
| In Progress | Coding 正在做 |
| Needs Testing | PR 已 Ready，等待 Testing |
| In Test | Testing 正在验收 |
| Done | PM 已合并/签署 |

### 10.3 沟通原则

- 默认异步；所有结论留在 PR/Issue。
- 不用“我觉得”代替证据；引用 AC/测试/截图。
- 冲突时回到 PRD/架构/测试文档；文档没写的，先补文档再争论。
- 不在 PR 里进行人身攻击；对事不对人。
- 阻塞超过 1 天，升级到 PM。

### 10.4 升级路径

```
Coding ↔ Testing 争议
  → 先按 TESTING.md 的判定标准
  → 仍有争议 → PM 仲裁
  → PM 决策写入 ADR/PRD
```

```
PM 决策有异议
  → 提 change request
  → 三方评估
  → PM 最终决定（或仓库 owner）
```

---

## 11. 首批任务建议（M1 启动）

### PM

1. 确认假设 A1–A15（特别是 UI 语言、分发；License 已采用 MIT，待确认）。
2. 冻结 M1 P0 范围。
3. 为每个 P0 故事补测试要点。
4. 建立 `docs/product/DECISIONS.md` 和 `docs/acceptance/` 目录。
5. 确认 clean-room 审计清单。
6. 审阅 `docs/acceptance/TEST_REPORT.md` 的 REJECT 结论，确认修复优先级。

### Coding

1. 按 `docs/acceptance/TEST_REPORT.md` 修复 BUG-01~09（优先 P0：01、02、03、04、06）。
2. 修 `TaskSort.compare` 严格弱序/空值/createdAt 兜底。
3. 修 `RecurrenceEngine` 的 `count`/`until`/`repeatFrom`/DST/周间隔语义。
4. 实现重复完成生成新实例（`seriesID`/`occurrenceIndex`）。
5. 修删除后 `onDisappear` 访问已删除对象。
6. 加 `VeyraUITests` target + accessibility identifiers。
7. 实现本地通知、JSON 备份。
8. 拆 `AppModel`，引入 `TaskStore` 协议；加 `VersionedSchema` 迁移。
9. **不要删除或弱化** `VeyraTests/Acceptance/` 中的验收用例。

### Testing

1. **已完成**：第 1 轮 57 个验收用例 + `docs/acceptance/TEST_REPORT.md`（79 tests，11 fail，REJECT）。
2. 保留现有验收用例；修复后按 `TEST_REPORT.md` 第 9 节复测。
3. 建 `VeyraUITests` target 和启动参数。
4. 写 P0 用户流 UI 测试。
5. 建 10k 任务性能基准。
6. 建 clean-room 检查脚本。
7. 写迁移 fixture 测试。

### 建议顺序

```
M1.1（数据/重复正确性）
  Coding: 排序修复 → 重复引擎修复 → 重复完成 → 删除安全 → 迁移
  Testing: 重复矩阵 → 持久化测试 → 迁移测试
  PM: 确认语义/范围

M1.2（界面/系统能力）
  Coding: QuickAdd/Detail 补全 → 搜索/排序 UI → 月历 → 通知 → 备份 → 可访问性
  Testing: UI 流 → 性能 → 通知 → 备份 → clean-room
  PM: 验收/发布准备
```

---

## 12. 反模式（不要这样做）

- Coding 自己给自己的 PR 打 `testing-passed`。
- Testing 直接修改产品代码。
- PM 写 Swift 代码。
- 为了赶进度跳过 AC。
- 把 TickTick 的图标/字符串/代码放进仓库。
- 在 main 上直接开发。
- 一个 PR 塞 5 个故事。
- 测试失败但标记为通过。
- 用 `sleep` 等 UI。
- 在 PR 里说“应该没问题”而没有证据。
- 发现数据丢失却先合并再修。
- 把 REA 原始 JSON 提交到仓库。
- 把“和 TickTick 一样”当作验收标准（应该以 PRD AC 为准）。

---

## 13. 快速检查清单

### 开发前

- [ ] 故事有 AC。
- [ ] 分支从最新 main 拉。
- [ ] 知道测试要点。
- [ ] 知道 clean-room 边界。

### 提 PR 前

- [ ] `make build` / `make test` 全绿。
- [ ] 新逻辑有测试。
- [ ] UI 有截图。
- [ ] Accessibility identifiers。
- [ ] 无调试代码。
- [ ] PR 描述完整。

### 合并前

- [ ] CI 全绿。
- [ ] Testing 通过。
- [ ] 测试报告存在。
- [ ] PM 复核。
- [ ] 无 P0/P1 缺陷。

### 发布前

- [ ] 全量回归。
- [ ] 性能/崩溃/备份。
- [ ] Clean-room 审计。
- [ ] 签名/公证。
- [ ] License/文档。

---

## 14. 签署

| 角色 | 确认已阅读并同意遵守 | 日期 |
|---|---|---|
| PM |  |  |
| Coding |  |  |
| Testing |  |  |

> 本流程的目标不是“流程本身”，而是让 PM、Coding、Testing 各自独立地做对事，并且任何结论都可追溯、可复现、可审计。

---

## 15. 本机测试环境注意事项（踩坑记录）

1. **跑测试前必须先杀掉残留实例**：`pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"`。
   残留的 Veyra 实例会让 `xcodebuild test` 的测试宿主卡在启动阶段（主线程停在 SwiftConcurrency `completeTaskWithClosure`，0% CPU，十几分钟不超时）。
2. **`usernoted` 卡住会让 reminder 测试全挂**：症状是 `UNUserNotificationCenter` 只登记 1 条请求，`M13ReminderAcceptanceTests` / `M13RegressionFixTests` 出现 `("1") is not equal to ("N")`，随后测试宿主卡死。
   修复：`killall -9 usernoted`（系统会自动重启该守护进程），然后重跑。
3. **同一时间只能跑一个 `xcodebuild test`**：多个 worktree 同时跑时，两个测试宿主共用同一 bundle id（`com.veyra.app`）会互相干扰并全部卡死。需要并行时，只跑各自的 `-only-testing:` 目标，全量回归由主控串行执行。
4. **`-only-testing:VeyraTests/<目录>` 匹配 0 个用例**：目录只是工程 group，测试类直接挂在 target 下。要写具体类名。
5. **截图能力不可用**：本机 `screencapture` 无屏幕录制权限（输出全黑），CUA 报 `cgWindowNotFound`。UI 验收改用：
   - `ImageRenderer` 离屏渲染 + 像素采样；
   - `NSLog` 打印真实运行 app 的 frame；
   - lldb 读取 `NSToolbar.items` / NSView 层级；
   - AX menu dump。
