# 验收报告索引

> **⚠️ 2026-11-29 起，本目录下所有 v1 分数作废。**
> 用户实测发现四象限、清单工具栏等面与 TickTick 差异巨大，原 Rubric v1 只衡量「结构是否存在」，未衡量画布占用、命令完整度与信息密度。
> 现行标准为 [`UIUX_SIMILARITY_RUBRIC.md`](UIUX_SIMILARITY_RUBRIC.md) **v2**（核心 ≥90%、次级 ≥85%、任一维度 ≥70%）。
> 重审与返工计划见 [`UIUX_GAP_AUDIT_2026-11-29.md`](UIUX_GAP_AUDIT_2026-11-29.md) 与 [`../sprints/SPRINT_M17C_PARITY.md`](../sprints/SPRINT_M17C_PARITY.md)。

## 2026-11-29 版式对齐审计（v2 口径）

| 报告 | 内容 | 结论 |
|---|---|---|
| [`UIUX_GAP_AUDIT_2026-11-29.md`](UIUX_GAP_AUDIT_2026-11-29.md) | 全量系统性差距 + 复盘 + 返工计划 | **目标未达成** |
| [`UIUX_AUDIT_MATRIX.md`](UIUX_AUDIT_MATRIX.md) | 四象限 14 条缺陷 | **38.6%** |
| [`UIUX_AUDIT_LIST_TOOLBAR.md`](UIUX_AUDIT_LIST_TOOLBAR.md) | 清单工具栏命令对照 | **≈55%** |

> 每一轮验收都由**独立 Testing 角色**执行，结论只有 `PASS` / `REJECT` 两种。
> 评分依据：[`UIUX_SIMILARITY_RUBRIC.md`](UIUX_SIMILARITY_RUBRIC.md) v2（核心面 ≥90%，次级面 ≥85%，任一维度 ≥70%，并需通过 G1–G6 硬门槛）。

## 历史状态（v1，已作废）

| 里程碑 | 报告 | UI/UX 对比 | 结论 |
|---|---|---|---|
| M1.3 | [`TEST_REPORT_M13.md`](TEST_REPORT_M13.md) | — | PASS |
| M1.3-B | [`TEST_REPORT_M13B.md`](TEST_REPORT_M13B.md) | [`UIUX_COMPARISON_M13B.md`](UIUX_COMPARISON_M13B.md) | PASS |
| M1.3-C | [`TEST_REPORT_M13C.md`](TEST_REPORT_M13C.md) | [`UIUX_COMPARISON_M13C.md`](UIUX_COMPARISON_M13C.md) | PASS |
| M1.4 | [`TEST_REPORT_M14.md`](TEST_REPORT_M14.md) | [`UIUX_COMPARISON_M14.md`](UIUX_COMPARISON_M14.md) | PASS |
| M1.5 UI Polish | [`TEST_REPORT_M15_UI_POLISH.md`](TEST_REPORT_M15_UI_POLISH.md) | [`UIUX_COMPARISON_M15_UI_POLISH.md`](UIUX_COMPARISON_M15_UI_POLISH.md) | PASS（第 5 轮） |
| M1.6-A 导入导出 | [`TEST_REPORT_M16A.md`](TEST_REPORT_M16A.md) | [`UIUX_COMPARISON_M16A.md`](UIUX_COMPARISON_M16A.md) | PASS（第 2 轮） |
| M1.6-B1 CSV/iCal 导入 | [`TEST_REPORT_M16B1.md`](TEST_REPORT_M16B1.md) | [`UIUX_COMPARISON_M16B1.md`](UIUX_COMPARISON_M16B1.md) | PASS（第 2 轮） |
| M1.6-C 任务详情 | [`TEST_REPORT_M16C.md`](TEST_REPORT_M16C.md) | [`UIUX_COMPARISON_M16C.md`](UIUX_COMPARISON_M16C.md) | PASS（第 2 轮） |
| M1.6-B2 分享/打印/URL | [`TEST_REPORT_M16B2.md`](TEST_REPORT_M16B2.md) | [`UIUX_COMPARISON_M16B2.md`](UIUX_COMPARISON_M16B2.md) | PASS（第 3 轮） |
| M1.7-A 设置九分页 | [`TEST_REPORT_M17A.md`](TEST_REPORT_M17A.md) | [`UIUX_COMPARISON_M17A.md`](UIUX_COMPARISON_M17A.md) | PASS（第 2 轮） |

## 阅读方式

1. 先看报告顶部的 **verdict** 与「第 N 轮」小节，历史轮次保留在下方。
2. 每个 P0/P1 缺陷都带**复现步骤**；修复后由 Testing 复测，Coding 不得自行关闭。
3. UI/UX 对比表按「IA / 布局 / 流程 / 视觉 / 键盘 / 行为 / 双语 / 空态」八维打分，并给出与 TickTick 的逐项差异。

## 测试执行注意

本机 `screencapture` 无屏幕录制权限、CUA 报 `cgWindowNotFound`，因此 UI 验收采用：
`NSLog` 几何实测 + `ImageRenderer` 离屏像素 + lldb 读取 `NSToolbar.items` / 视图层级 + AX menu dump。
详见 [`../engineering/AGENT_WORKFLOW.md`](../engineering/AGENT_WORKFLOW.md) §15。
