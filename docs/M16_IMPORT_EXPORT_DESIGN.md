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
- `data` 覆盖 20 个实体类型：任务、清单、标签、`taskTags` 连接表、检查项、文件夹、Section、过滤器、重复例外、笔记、模板、附件元数据、习惯、打卡、专注记录、倒数日、便签、矩阵配置/象限、活动记录。`taskTags` 会随备份保留；恢复后 `reconcileTaskTagJoins()` 仍会做一致性重建。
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
| `merge` | 按稳定 ID 合并：不存在→插入；存在→`modifiedAt` 新者胜；子任务/检查项按 ID 并集；tombstone 按 `modifiedAt` 胜；附件保留本地 `localPath`。 |
| `skipDuplicates` | 只插入本地不存在的记录，已有记录完全不动。 |

## 导出格式

- **Markdown**：按清单 → Section 分组，保留标题、标签、到期/完成日期、优先级、完成态、子任务层级、检查项与备注。
- **CSV**：UTF-8 BOM + LF + RFC 4180 转义；固定 16 列：`id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at`。
- **iCal**：`VCALENDAR`；有日期的任务输出 `VEVENT`（含 `UID`/`DTSTAMP`/`DTSTART`/`SUMMARY`，`TZID` 使用系统时区；有 `startDate` 时输出 `DTEND=dueDate`，仅 dueDate 时省略 `DTEND`；重复任务带 `RRULE`，重复例外带 `EXDATE`，提醒偏移带 `VALARM`），无日期任务输出 `VTODO`。内容行按 75 octet 折行，UID 稳定为 `<uuid>@veyra.local`。
- **RRULE 月度模式**：`RecurrenceRule` 新增 `monthlyWeekday`（1=周日…7=周六）与 `monthlyWeekdayOrdinal`（1…5；-1=最后一个）。`monthDays` 非空时优先输出 `BYMONTHDAY`；否则输出 `BYDAY=2TU` / `BYDAY=-1TU`。重复编辑器的「每月」分支提供「按月日 / 第 N 个星期」互斥选择。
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
- 恢复合并按 `modifiedAt` 新者胜；无 `modifiedAt` 的实体（清单/标签/检查项/打卡/活动/`taskTags`）在 merge 时保留本地。
- 快照保留策略为最近 3 份或 30 天（先到者为准），每次恢复前清理。

## 旧备份兼容（round 1 → round 2）

- `formatVersion` 保持 **1**，`schemaVersion` 保持 **3**；新增的 `taskTags`、`mimeType`、`monthlyWeekday`/`monthlyWeekdayOrdinal` 都是 optional/可缺省字段，不提升版本号。
- round-1 备份的键名是 `groups` / `activities`，且没有 `taskTags`、附件没有 `mimeType`。`BackupData`、`BackupCounts`、`BackupAttachment` 使用自定义解码：
  - `groups` → `projectGroups`
  - `activities` → `activityItems`
  - 缺失 `taskTags` → `[]`
  - 缺失 `mimeType` → `application/octet-stream`
- `dataSHA256` 仍然校验文件中原始 `data` 对象的规范化 JSON，因此旧备份无需重新编码即可通过校验。
- 新写出的备份始终包含 20 个实体；旧备份读入后会以 20 实体的内存表示继续处理。
