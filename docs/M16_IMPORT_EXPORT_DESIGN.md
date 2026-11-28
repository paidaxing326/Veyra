# M1.6-A 导入导出与备份技术说明

## 范围

本轮只实现 **M1.6-A**：

- DAT-16 / DAT-17：单文件 JSON 备份与恢复（`.veyra`，UTF-8 JSON）。
- IMP-01 / 02 / 03 / 04 / 10：Markdown、CSV、iCal、TXT 导出。

不包含 CSV / iCal 导入、ZIP 打包、附件二进制打包、重启换 store。

## 备份文件契约

```json
{
  "format": "veyra.backup",
  "formatVersion": 1,
  "schemaVersion": 3,
  "appVersion": "<CFBundleShortVersionString>",
  "createdAt": "<ISO8601>",
  "counts": { "tasks": 0, "projects": 0, "...": 0 },
  "dataSHA256": "<hex>",
  "data": { "tasks": [], "projects": [], "...": [] }
}
```

- `dataSHA256` 是对 `data` 规范化 JSON（sorted keys、无多余空白）的 SHA-256。导入时重新计算并比对；不匹配直接拒绝，不触碰 store。
- `counts` 是逐实体计数。导入时与 `data` 重新计数比对；不一致视为损坏文件。
- `formatVersion` / `schemaVersion` 任一不受支持都拒绝，错误信息为中英双语。
- `data` 覆盖全部用户数据：清单、文件夹、Section、标签、任务、子任务、检查项、过滤器、笔记、模板、习惯、打卡、专注记录、倒数日、附件元数据、重复例外、便签、矩阵配置/象限、活动记录。派生的 `TaskTag` 连接表不写入备份，恢复后由 `reconcileTaskTagJoins()` 重建。
- 附件只保存元数据（文件名、MIME/UTI、大小、相对路径），不复制二进制。

## 恢复流程

1. **Dry-run**：解析并校验文件，在独立 `ModelContext` 中按稳定 UUID 与本地记录比对，返回：
   - 新增记录数
   - 跳过的重复记录数
   - 内容冲突数
   - 逐实体计数
   - 本地记录数（用于“替换全部”的删除警告）
2. **恢复前快照**：先把当前库写成
   `~/Library/Application Support/Veyra/Backups/pre-restore-<timestamp>.veyra`。
   写失败则中止，当前库不变。
3. **单事务恢复**：在独立 `ModelContext` 上执行删除/插入/合并，最后一次 `save()`。任何一步抛错都会 `rollback()`，store 保持原样。
4. **刷新 UI**：主 context 重新 `refresh()`，重建 `TaskTag` 连接表，清空 undo 栈，并刷新 ModuleStore / ContentStore。

### 冲突策略

| 策略 | 行为 |
| --- | --- |
| `replaceAll` | 清空当前库（含 TaskTag 连接表），导入备份全部记录。 |
| `merge` | 按稳定 ID 去重，保留本地已有记录；对任务/笔记做标签并集。 |
| `skipDuplicates` | 只插入本地不存在的记录，已有记录完全不动。 |

## 导出格式

- **Markdown**：按清单 → Section 分组，保留标题、标签、到期/完成日期、优先级、完成态、子任务层级、检查项与备注。
- **CSV**：UTF-8 BOM + RFC 4180 转义；列包含 ID、标题、清单、Section、标签、优先级、到期/开始/完成时间、RRULE、备注、父任务、类型、时间戳、检查项。
- **iCal**：`VCALENDAR`；有日期的任务输出 `VEVENT`（含 `UID`/`DTSTAMP`/`DTSTART`/`DTEND`/`SUMMARY`，重复任务带 `RRULE`），无日期任务输出 `VTODO`。内容行按 75 octet 折行，UID 稳定为 `<uuid>@veyra.local`。
- **TXT**：按清单分组的纯标题列表，`[ ]` / `[x]` 表示完成态，缩进表示子任务。

导出前预览固定取前 20 行；导出成功后提供「在 Finder 中显示」。

## 入口

`SettingsView` 新增 `Section("settings.data")`：

- 导出… → `ExportSheet`（格式、范围、前 20 行预览、保存、Finder 显示）
- 备份… → `BackupRestoreSheet(mode: .backup)`
- 从备份恢复… → `BackupRestoreSheet(mode: .restore)`（选择文件 → dry-run 摘要 → 策略 → 确认）

## 测试

`VeyraTests/M16ImportExport/` 覆盖：

- 完整往返（任务字段、标签、清单、分组、子任务、笔记、模板、习惯、专注、倒数日、附件元数据等）
- 三种冲突策略
- pre-restore 快照
- 损坏 JSON / 错误格式 / 版本不兼容 / 缺字段 / 校验和不符 / 计数不符
- 事务回滚（注入保存前失败）
- CSV 表头、BOM、中文、引号/逗号/换行转义
- iCal 必填字段、RRULE、UID 稳定、75 字节折行、最小解析器读回
- Markdown / TXT 结构断言
- 预览 20 行

## 构建配置说明

Xcode 27 下重新生成工程时，`xcodegen` 不再输出旧工程中的若干默认设置，导致测试 bundle 无法加载/链接。`project.yml` 补充了：

- `PRODUCT_NAME = "$(TARGET_NAME)"`
- `ENABLE_TESTABILITY = YES`
- `ALWAYS_SEARCH_USER_PATHS = NO`
- `CLANG_ENABLE_MODULES = YES`
- 测试目标 `BUNDLE_LOADER = "$(TEST_HOST)"`
- Debug 关闭 `ENABLE_HARDENED_RUNTIME`（Release 保持开启），否则 ad-hoc 测试 bundle 在宿主进程中会报 Team ID 不匹配。

## 已知限制

- 备份不含附件二进制；跨设备恢复时附件文件需单独迁移。
- 备份 JSON 中 `RecurrenceRule.weekdays/monthDays` 以数组形式编码，不同运行可能顺序不同；校验和针对“写出的那份 data”计算，不承诺跨次导出字节级确定性。
- 恢复不做跨设备字段级合并（除任务/笔记标签并集）；同 ID 记录以本地为准。
