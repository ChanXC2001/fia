# PITLINE Phase 3 Roadmap

## 一、Phase 3 总目标

把 Phase 0–2E 沉淀的"已经对的事"全部**固化、激活、量化**,完成
PITLINE 从"单赛季原型"到"多赛季可回归数据产品"的关键跃迁。

继续遵守 Phase 2A–2D 已确立的体例:
- offline-first,无真实 API
- 无第三方运行时依赖(系统 SQLite3 不算第三方)
- Runbook + manifest + validator 三件套
- 每个子阶段单点变更
- 真实 API 接入留给 Phase 4+

## 二、子阶段路线图

```
Phase 3A — Test Infrastructure                    (~2h)
   ↓ 把 Phase 2E 已被验证的"用户感知正确"结论固化成 Swift Testing 单测

Phase 3B — SQLite Runtime Activation              (~3h)
   ↓ 让 App 真正运行时读 PitlineArchive.seed.sqlite,JSON 仍是降级路径

Phase 3C — Multi-Season Selector                  (~2h)
   ↓ 解锁 2020-2026 七个赛季切换,沉没成本变现

Phase 3D — Performance & UX Audit                 (~1.5h)
   ↓ 用 AvdLee Instruments + swiftui-ux-review 量化性能与拆分机会

Phase 3E — Phase 3 Lock                           (~1h)
   ↓ 全套回归 + AGENTS.md 更新 + 准备进入 Phase 4 Widget Extension
```

总估时:**8–10 小时**,可分散到多个会话。

---

## 三、Phase 3A — Test Infrastructure

### Goal
把 Phase 2E 自动化产出的所有"经过验证的事实"固化成 Swift Testing 单测,
不再依赖 simctl 重跑。每一次未来的重构都要先过测试网。

### Decision Point
**首次需要修改 `.xcodeproj`**(添加 PITLINETests target)。AGENTS.md 要求
"unless the user explicitly asks",这里需要你点头。

### Scope
新增:
- `PITLINETests/` Swift Testing target
- `PITLINETests/PitlineModelsTests.swift`
- `PITLINETests/RepositoryTests.swift`
- `PITLINETests/CountdownLogicTests.swift`
- `PITLINETests/TimezoneRenderingTests.swift`
- `Docs/PITLINE_Phase3A_Runbook.md`
- `DataSeeds/phase3a_manifest.json`

不变:
- 应用代码不为了"可测"提前重构(只在被测时才小动)
- 不引入测试第三方框架(用原生 Swift Testing)

### Core Test Set (≥ 12 个测试)

| 测试名 | 锁定 |
|--------|------|
| `timezoneMatrix_Miami` | Phase 2E §B 五时区结果 |
| `displayLocalStart_fallsBackWhenRaceStartAtNil` | Phase 2D 降级路径 |
| `displayTimeReference_modernBranch` | `raceStartAt != nil` 返回"设备本地时间" |
| `displayTimeReference_legacyBranch` | `raceStartAt == nil` 返回 `timezone` |
| `countdownValues_negativeRemainingClampsToZero` | Phase 2E §四.D 零穿越 |
| `countdownValues_dayBoundary` | 86400 整除边界 |
| `pitlineInstant_decodeWithFractionalSeconds` | ISO8601 多种格式 |
| `pitlineInstant_decodeUTCZ` | `Z` 后缀 |
| `localRepository_loadsSnapshot2026` | 22 races 加载 |
| `localRepository_findsByID_O1` | dictionary index 命中 |
| `appStore_timezoneRevisionIncrements` | NSSystemTimeZoneDidChange 订阅生效 |
| `session_displayDateAndTime` | Session 结构化字段 |

### Validation
```bash
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test
python3 Scripts/validate_phase3a_test_coverage.py  # NEW
# 加上 2B-2E 全套回归
```

### Tools
- `swift-testing-pro` skill(Paul Hudson 原版)
- `swiftui-expert-skill` (AvdLee) — Swift Testing 最佳实践
- XcodeBuildMCP `test_sim` 工具

### Exit Criteria
- ≥ 12 个测试,全部 pass
- 5 时区矩阵由断言锁定,不再依赖 8 张 simctl 截图
- Phase 2B–2E 验证脚本回归全绿

---

## 四、Phase 3B — SQLite Runtime Activation

### Goal
把 `DataSeeds/build/PitlineArchive.seed.sqlite`(1.9MB,Phase 1E 生成)
真正在 App 内运行时读取,JSON 路径降级到 fallback。

### Decision Point
**SQLite 访问层用什么?**
- 选 1:**Apple 系统 `import SQLite3`(C API)** ✅ 推荐 — 零第三方依赖,符合护栏
- 选 2:GRDB(Swift) ❌ — 违反"无第三方依赖"原则
- 选 3:SwiftData ❌ — 需要重新建模 + iOS 17+ 限制

### Scope
新增:
- `PITLINE/Resources/PitlineArchive.sqlite`(从 DataSeeds 拷贝)
- `PITLINE/Data/SQLiteRepository.swift`(实现 PitlineRepositoryProtocol)
- `PITLINE/Data/SQLiteConnection.swift`(actor-isolated 包装)
- `Docs/PITLINE_Phase3B_Runbook.md`
- `DataSeeds/phase3b_manifest.json`
- `Scripts/validate_phase3b_sqlite_runtime.py`

修改:
- `LocalRepository` 改名为 `JSONFallbackRepository`
- 新增 `CompositeRepository` 实现加载顺序:SQLite → JSON → 内存 fallback

### Loading Order
```
1. PitlineArchive.sqlite       (新主路径,Phase 3B)
   ↓ 失败
2. PitlineSnapshot.2026.json  (Phase 2A)
   ↓ 失败
3. MockData.json              (legacy)
   ↓ 失败
4. 内存 minimal snapshot      (兜底)
```

### Schema Reference
`Docs/PITLINE_Archive_Schema_v0.sql` 已定义:
- `seasons / drivers / teams / circuits / races / sessions`
- `driver_season_standings / constructor_season_standings`(Phase 0 解耦的身份+排名)

Phase 3B 实现"读"路径,**不**改 schema。

### Validation
```bash
python3 Scripts/validate_phase3b_sqlite_runtime.py
# 跑 Phase 3A 测试,确认 SQLite 路径下也能 pass
xcodebuild test ...
```

新 validator 检查:
- `PITLINE/Resources/PitlineArchive.sqlite` 存在
- `import SQLite3` 在源代码中出现
- `SQLiteRepository` 实现 `PitlineRepositoryProtocol`
- `JSONFallbackRepository` 名字保留(降级路径)
- 22 races / 21 teams / 20 drivers 数量与 JSON 一致

### Tools
- `swift-concurrency-pro` skill(actor 隔离)
- `swiftui-expert-skill` 的 references

### Exit Criteria
- App 启动 22 races 来自 SQLite
- Phase 3A 测试全 pass(现在数据来源不同)
- 启动耗时 < +200ms vs JSON
- 强制删 SQLite 文件后,fallback 到 JSON 仍工作

---

## 五、Phase 3C — Multi-Season Selector

### Goal
让用户在 2020–2026 七个赛季间切换。这是 Phase 1 的全部 ETL 投入第一次
对用户可见。

### Decision Point
**赛季选择器放哪里?**
- 选 1:Profile 顶部(简单,但用户路径远)
- 选 2:Dashboard 顶部 toolbar(显眼,但占头部空间)
- 选 3:**Settings sheet,从 Profile 入口召唤**(克制,推荐)
- 选 4:全局浮层(过度)

### Scope
新增:
- `PITLINE/Features/Profile/SeasonPicker.swift`
- `Docs/PITLINE_Phase3C_Runbook.md`
- `DataSeeds/phase3c_manifest.json`
- `Scripts/validate_phase3c_multi_season.py`
- `DataSeeds/phase3c/screenshots/` (7 张赛季首页 + 1 张 picker)

修改:
- `AppStore` 加 `var selectedSeason: Int = 2026`(observable)
- `AppStore` 加 `func switchSeason(_ year: Int)` 重载 snapshot
- `RootShell` 已有 `.id(timezoneRevision)` → 加 `.id(selectedSeason)` 或合并

### UX Flow
```
Profile → "赛季归档" 入口 → SeasonSheet 出现 →
选 2024 → sheet 关闭 → Dashboard 渲染 2024 数据
```

### Loading Strategy
- SQLite query `SELECT * FROM races WHERE season=?` 按需查询
- AppStore 缓存 `[Int: PitlineSnapshot]`,避免重复加载
- 切换时不重启 App,只 .id() 重 diff

### Validation
新 validator:
- 7 个赛季 ID 在 SQLite 都存在
- 每个赛季 `races count >= 15`(F1 完整赛季)
- AppStore.selectedSeason 默认 2026

### Tools
- `swiftui-ui-patterns` skill(picker 设计)
- `swiftui-ux-review` skill(集成位置审计)
- XcodeBuildMCP `screenshot` 抓 7 张赛季首页

### Exit Criteria
- 7 个赛季都可切,无崩溃
- 切换 < 300ms
- Phase 3A 测试在每个赛季下都过(参数化测试)
- 7 张赛季首页截图归档

---

## 六、Phase 3D — Performance & UX Audit

### Goal
用刚装的 AvdLee Instruments 工具链量化性能,用 199-bio 的
`swiftui-ux-review` skill 审计两个最大文件,**只立项不实施修复** —
保持 Phase 3 稳定,修复推到 Phase 3D.1 / Phase 4 相邻轨道。

### Scope
新增:
- `DataSeeds/phase3d/traces/`(Instruments .trace 文件存档)
- `DataSeeds/phase3d/ux_reviews/`(skill 审计 markdown 输出)
- `Docs/PITLINE_Phase3D_Runbook.md`
- `DataSeeds/phase3d_manifest.json`

不变:
- 应用代码 0 改动
- 仅产出"待办报告"

### Audit Surfaces

| 文件 | 行数 | 审计重点 |
|------|------|---------|
| [WidgetsScreen.swift](../PITLINE/Features/Widgets/WidgetsScreen.swift) | 449 | 拆分机会 + Liquid Glass 适配 |
| [LiveRaceSheet.swift](../PITLINE/Features/LiveRace/LiveRaceSheet.swift) | 414 | async lap ticker 性能 + 事件流 layout |
| [DashboardScreen.swift](../PITLINE/Features/Dashboard/DashboardScreen.swift) | 320(改后) | Phase 2E 修复后是否引入新性能问题 |
| `CountdownView` × 3 instances | — | 同屏 3 个 TimelineView 是否抖动(原 Phase 2E §四.D 留下来的悬念) |

### Instruments Trace Sessions

```bash
# AvdLee skill 工具
python3 ~/.claude/skills/swiftui-expert-skill/scripts/record_trace.py \
  --bundle com.xc.PITLINE \
  --duration 10 \
  --output DataSeeds/phase3d/traces/dashboard_idle.trace

python3 ~/.claude/skills/swiftui-expert-skill/scripts/analyze_trace.py \
  DataSeeds/phase3d/traces/dashboard_idle.trace
```

3 个场景:
1. Dashboard 静止 10 秒(CountdownView × 1 + 滚动停止)
2. Schedule 列表滚动(CountdownView × 12+ 同屏)
3. LiveRaceSheet 打开 5 秒(async lap ticker)

### Exit Criteria
- 3 个 trace 归档,有 hang/hitch 报告
- 2 个 UX review markdown 报告归档,列出 top-3 拆分项
- Phase 3D issue list 写入 manifest,严格不修复

---

## 七、Phase 3E — Phase 3 Lock

### Goal
最终对外宣告 Phase 3 完结,准备进入 Phase 4(Widget Extension)。

### Scope
- 跑全套 validators(2B/2C/2D/2E + 3A/3B/3C/3D)
- 跑 Phase 3A 全部 unit tests
- 双 build(simulator + generic iOS)
- 更新 [AGENTS.md](../AGENTS.md) Phase 3 段落
- (可选) Git tag `phase-3-complete`

### Exit Criteria
- 所有 manifest `overall: pass`
- 测试 ≥ 12 个全 pass
- 真机 Phase 2E 5-min checklist 完成(item 1 + 2 真机签字)
- AGENTS.md 反映 Phase 3 全部子阶段

---

## 八、风险登记

| 风险 | 子阶段 | 缓解 |
|------|--------|------|
| 修 .xcodeproj 出错 | 3A | 改前 backup + git status;XcodeBuildMCP 代劳 |
| SQLite C API retain/release 错 | 3B | 全 actor 包裹;参考 Apple 文档 |
| 多赛季切换状态污染 | 3C | `.id(selectedSeason)` 强制重 diff |
| AvdLee Python 依赖缺失 | 3D | 提前 `pip install` 检查 |
| Phase 3 总规模过大 | 全 | 一次只开一个子阶段,先关再下一个 |

## 九、决策点汇总(需要你拍板的)

| # | 时机 | 选项 | 我的推荐 |
|---|------|------|---------|
| 1 | 3A 开始前 | 是否允许改 `.xcodeproj` 加 Tests target | 允许(Tests target 是必要基础设施) |
| 2 | 3B 开始前 | SQLite 访问用 C API / GRDB / SwiftData | **C API**(零依赖) |
| 3 | 3C 开始前 | 赛季切换 UI 入口位置 | **Profile → Settings sheet** |
| 4 | 3D 之前 | Instruments trace 真机还是模拟器 | 模拟器够用,真机做 LiveRace |
| 5 | 3E | 是否打 git tag `phase-3-complete` | 打 |

## 十、退出标准(整个 Phase 3)

- ✅ 5 个子阶段 manifest 全 `overall: pass`
- ✅ ≥ 12 个 Swift Testing 单测全 pass
- ✅ App 运行时数据来源是 SQLite,JSON 仅 fallback
- ✅ 7 个赛季都可切换,有截图证据
- ✅ Performance trace + UX review 报告归档
- ✅ AGENTS.md 更新
- ✅ 真机手测清单完整(可选)
- ✅ Phase 4(Widget Extension)的前置依赖(SQLite + Tests)就位

---

## 十一、Phase 3 与 Phase 4 的衔接

Phase 4 是 **Widget Extension**:
- 复用 SQLite(Phase 3B 落地后,App Group 共享 .sqlite 文件)
- 复用结构化 displayLocalStart 字符串
- 复用 multi-season(Widget 也能切赛季)
- 用 Phase 3A 测试网兜底重构

如果跳过 Phase 3,Phase 4 会被迫重新做 SQLite 集成 + 测试基建,风险高。
所以 Phase 3 是 Phase 4 的**强前置**。
