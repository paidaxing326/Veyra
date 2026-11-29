# Veyra 文档中心

> Veyra 是一个 **本地优先（local-first）** 的 macOS 任务管理器，用 Swift / SwiftUI / AppKit 构建，目标是把 TickTick 的日常能力完整搬到本地：无账号、无云同步、无 AI。
> 本目录是产品、设计、工程、验收与研究资料的**唯一入口**。

---

## 目录结构

| 目录 | 内容 | 主要读者 |
|---|---|---|
| [`product/`](product/) | 产品愿景、PRD、需求规格、差距分析、路线图、决策记录 | PM / 所有人 |
| [`design/`](design/) | 设计系统、交互规格、技术架构、模块技术设计、逆向工程笔记 | Design / Coding |
| [`engineering/`](engineering/) | 研发流程、测试策略、Clean-room 合规审计 | Coding / Testing |
| [`sprints/`](sprints/) | 各冲刺的范围、退出标准、验收口径 | PM / Coding / Testing |
| [`acceptance/`](acceptance/) | 逐轮验收报告、TickTick UI/UX 相似度对比与评分 | Testing / PM |
| [`research/`](research/) | TickTick 功能清单、界面审计、数据模型、完整性复核 | Research / PM |
| [`reverse-engineering/`](reverse-engineering/) | REA 静态分析产物：schema、符号表、原始 JSON（git-ignored） | Research |
| [`assets/`](assets/) | 截图等静态资源（git-ignored） | — |

---

## 从哪里开始

- **想了解产品做什么** → [`product/PRD.md`](product/PRD.md) → [`product/REQUIREMENTS_V1.md`](product/REQUIREMENTS_V1.md)
- **想了解为什么这样设计** → [`product/DECISIONS.md`](product/DECISIONS.md) → [`design/DESIGN.md`](design/DESIGN.md)
- **想了解怎么实现** → [`design/ARCHITECTURE.md`](design/ARCHITECTURE.md) → 各模块技术设计
- **想加入开发** → [`engineering/AGENT_WORKFLOW.md`](engineering/AGENT_WORKFLOW.md) → [`engineering/TESTING.md`](engineering/TESTING.md)
- **想看当前质量** → [`acceptance/README.md`](acceptance/README.md)
- **想看还差什么** → [`product/NEXT_STEPS.md`](product/NEXT_STEPS.md) → [`product/GAP_ANALYSIS_FULL.md`](product/GAP_ANALYSIS_FULL.md)

---

## 文档约定

1. **单一事实来源**：每个主题只在一个地方维护，其它文档用链接引用，不复制正文。
2. **可追溯**：每条需求有 `REQ-*` 编号，每条验收标准有 `AC-*` 编号，测试报告引用编号而不是复述。
3. **中英双语**：文档以中文为主，关键术语首次出现时给出英文；用户可见文案一律走 String Catalog。
4. **Clean-room**：只描述**行为与格式兼容性**，不得粘贴 TickTick 的代码、图标、文案或资产名（见 [`engineering/CLEAN_ROOM_AUDIT.md`](engineering/CLEAN_ROOM_AUDIT.md)）。
5. **变更即提交**：文档改动与对应代码改动放在同一个 PR / 分支里，避免文档漂移。

---

## 维护规则

- 新增顶层文档前先确认它属于哪个子目录；不确定就放进最接近的目录，并在本页登记。
- 移动文档时必须同步修正所有引用（Markdown 链接、代码注释里的 `docs/...` 路径）。
- 截图统一放 `assets/`，按 `<主题>_<日期>/` 命名，且保持 git-ignored。
