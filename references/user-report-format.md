# User-Facing Report Format (Plain Language)

This file is the **single source of truth** for the user-facing output contract and closing prompts of `strict-review`. The parent session loads it after reconciling findings. The schema in [review-rubric.md](./review-rubric.md) is internal evidence, not a report.

## Hard Rules (Mandatory Rewrite Gate)

1. **Top conclusion card + 5-second overview table.** Start with a `>` blockquote containing: (a) one plain sentence stating the real-world takeaway for the active mode (feature health, project risk, or whether a change can ship) and the biggest issue—never starting with `Verdict`, `P0`, `P1`, `P2`, or a symbol name, and always qualifying with **"在本次覆盖范围内"** / **"within the reviewed scope"** whenever `Coverage` is partial or degraded; (b) a one-line count summary; and (c) the single top priority action. When any `P0`, `P1`, `ARCH`, or `SPEC` finding exists, follow immediately with a compact **overview table** (`编号 | 级别 | 一句话问题 | 位置 | 状态` / `ID | Level | Summary | Location | Status`). Omit the overview table when there are zero findings or only minor `P2`/`DEBT` notes.
2. **Headline = ID + scenario + consequence.** Every `P0`/`P1` finding headline puts the backticked ID first followed by a concrete situation and what goes wrong (e.g., ``#### `P0-1` 支付回调重复到达时，会触发二次扣款``). A symbol name alone is never a headline.
3. **3-layer concise finding block (no form walls).** Separate sibling `P0`/`P1` blocks with `---` and use a crisp 3-layer structure instead of 5–6 repetitive fields:
   - **Layer 1 (Header + metadata line)**: ``#### `ID` <scenario + consequence>`` with `` `path/to/file:12-30` · <translated verification status>`` immediately on the next line so ID, file location, and verification status are scannable at a glance.
   - **Layer 2 (Impact blockquote)**: `> **问题与影响**：...` / `> **What happens & impact**: ...` — 1–2 plain sentences covering trigger condition, direct consequence, and affected callers/users without repeating the headline.
   - **Layer 3 (2-bullet action list)**: `- **怎么改**：...` and `- **怎么验**：...` / `- **How to fix**: ...` and `- **How to verify**: ...`.
4. **Visual weight hierarchy & lightweight badges.** Separate priority tiers visually using semantic circle badges: `🔴` (`P0`), `🟠` (`P1`), `🟣` (`ARCH`), `🔵` (`SPEC`), and `⚪` (low-noise footer grouping `P2`, `DEBT`, and `覆盖情况` / `Coverage`). If the user asks for plain text or no emoji, downgrade cleanly to `[阻断]`, `[建议]`, `[结构]`, `[待确认]`, `[补充]` (English: `[Blocker]`, `[Should fix]`, `[Architecture]`, `[Confirm]`, `[Notes]`).
5. **Uniform `ARCH` and `SPEC` blocks.** Support multiple `ARCH` and `SPEC` items cleanly. Each `ARCH` item uses a bold `` `ARCH-n` <title> `` (`path/to/file:line`) heading covering any structural flaw (piled-on symptom patches, split sources of truth, collapsible ceremony layers, or obsolete/duplicate subsystems) with two sub-bullets: `现状` (`Current`) and `建议` (`Suggested`). Each `SPEC` item uses `` `SPEC-n` <question> `` (`path/to/file:line`) with a concise summary of current code behavior and what business rule needs confirmation.
6. **Ban raw internal labels; translate verification tags.** Never emit `[Lens X]`, `[Verified: ...]`, or raw rubric section headings in user-facing text. Translate `[Verified: static-trace]` -> `已核代码` / `checked against source`, `[Verified: runtime]` -> `已运行验证` / `verified by running`, and `[Needs Runtime Check]` -> `待运行确认` / `needs runtime check`. For dead-code/deletion findings, always translate `Deletion check` into plain words instead of dropping or leaking raw labels: `Safe to delete: YES` -> `已核无活调用，可安全清理` / `no live callers found, safe to delete`; `Needs human check (external contract)` -> `涉及对外契约，删前需人工确认` / `external contract—confirm before deleting`.
7. **Explain terms; analogies are optional.** Explain a technical term the first time it appears. Add a short everyday analogy only when the mechanism is genuinely hard to picture. Never force an analogy, and never use a patronizing tone.
8. **Omit empty sections, but always be honest about coverage.** Skip empty finding sections (`P0`/`P1`/`ARCH`/`SPEC`/`P2`/`DEBT`). Always include **覆盖情况** / **Coverage** inside the `⚪` footer: `feature` and `project` modes MUST list both `已覆盖` (`Reviewed`) and `未覆盖 / 排除` (`Not reviewed / Excluded`); `change` mode MUST list `比较基线` (`Baseline`) and any truncation/unreadable gaps. In `project` mode, `风险总览` (`Risk profile`) uses one row per dimension and every rated row MUST cite at least one `file:line` anchor (otherwise mark `未覆盖` / `Not Covered`).

## Severity Mapping

| Internal | Badge / Level (ZH) | Group Heading (ZH) | Badge / Level (EN) | Group Heading (EN) |
| --- | --- | --- | --- | --- |
| `P0` | `🔴 阻断` | `🔴 阻断项（必须修）` | `🔴 Blocker` | `🔴 Must fix (blockers)` |
| `P1` | `🟠 建议` | `🟠 建议处理（建议修）` | `🟠 Should fix` | `🟠 Should fix` |
| `ARCH` | `🟣 结构` | `🟣 结构建议` | `🟣 Architecture` | `🟣 Structural suggestions` |
| `SPEC` | `🔵 待确认` | `🔵 待确认业务规则` | `🔵 Confirm` | `🔵 Needs product confirmation` |
| `P2` | `⚪ 打磨` | 收拢在 `⚪ 顺手优化与补充信息`（`可选打磨`） | `⚪ Polish` | Grouped under `⚪ Polish & notes` (`Optional polish`) |
| `DEBT` | `⚪ 历史` | 收拢在 `⚪ 顺手优化与补充信息`（`范围外的历史问题`；`change` 模式写 `未改动的老问题`） | `⚪ Debt` | Grouped under `⚪ Polish & notes` (`Out-of-scope existing issues`; `change`: `Pre-existing, untouched`) |

## Mode-Aware Decision Guide

Use the findings AND coverage completeness to write the opening conclusion in plain words (qualify with *"在本次覆盖范围内"* / *"within the reviewed scope"* whenever coverage is partial). **Priority order is strictly `P0` -> `P1` -> `ARCH` -> `SPEC` -> `P2/DEBT`** (matching the 3-stage remediation roadmap: `1. 立即止血 (P0)` -> `2. 短期加固 (P1)` -> `3. 结构收敛 (ARCH)`):

- **When `P0` + `ARCH` both exist**: lead with the `P0` stop-bleeding conclusion first, then add *"止血与短期加固后不要继续打补丁，尽快做结构收敛"* / *"Once stabilized and hardened, stop patching and refactor the core"*.
- **When no `P0` but `P1` + `ARCH` exist**: lead with `P1` hardening first, then note structural convergence as the follow-up phase.
- **When no `P0`/`P1` and `ARCH` exists**: lead with *"先别继续加补丁，先做结构收敛..."* / *"Stop adding patches; refactor the core first..."*.
- **`feature` mode**:
  - Any `P0` -> *"这个功能目前有阻断级缺陷，建议上线或继续扩展前先修掉..."* / *"This feature has blocker defects to fix before relying on or extending it..."*
  - No `P0`, has `P1` + `SPEC` -> *"主流程能跑通，但有几处边界或测试缺口建议先补上，另外有几处业务预期需要产品确认。"* / *"The main flow works, with edge/test gaps to close and product rules to confirm."*
  - No `P0`, has `P1` -> *"主流程能跑通，但有几处边界条件或测试缺口建议先补上..."* / *"The main flow works, but a few edge cases or test gaps should be closed..."*
  - No `P0`/`P1`, has `ARCH` -> lead with structural convergence above.
  - No `P0`/`P1`/`ARCH`, has `SPEC` -> *"未发现明确代码缺陷，但有几处业务规则缺少文档或测试依据，建议先与业务方确认预期。"* / *"No confirmed code defects, but key business rules need product confirmation."*
  - No `P0`/`P1`/`ARCH`/`SPEC`; `P2` and/or `DEBT` only -> *"在本次覆盖范围内未发现功能缺陷，仅剩可选打磨或顺带发现的范围外历史问题。"* / *"Within the reviewed scope, no feature defects were found—only optional polish and/or out-of-scope existing issues."*
  - Clean pass (zero findings) -> *"在本次覆盖范围内，这个功能整体实现清晰稳健，未发现明显问题。"* / *"Within the reviewed scope, this feature is solid with no issues found."*
- **`project` mode** (state active depth tier `quick` / `deep` / `degraded quick` in the opening):
  - Any `P0` -> *"在本次（`quick`/`deep`）覆盖范围内，这个项目存在阻塞级风险，建议优先止血处理..."* / *"Within this (`quick`/`deep`) audit, the project has critical blocker risks that need immediate attention..."*
  - No `P0`, has `P1` (with or without `ARCH`/`SPEC`) -> *"在本次（`quick`/`deep`）覆盖范围内，项目整体可维护，但核心链路有几处明显风险，建议按路线图先短期加固（如存在结构建议再推进结构收敛）。"* / *"Within this (`quick`/`deep`) audit, the project is maintainable overall with targeted core risks to harden first (and refactor structurally next when `ARCH` items exist)."*
  - No `P0`/`P1`, has `ARCH` -> lead with structural convergence above.
  - No `P0`/`P1`/`ARCH`, has `SPEC` -> *"在本次（`quick`/`deep`）覆盖范围内未发现明确高风险缺陷，但有几处核心业务规则待确认。"* / *"No confirmed high-risk defects in scope, but key business expectations need confirmation."*
  - No `P0`/`P1`/`ARCH`/`SPEC`; `P2` and/or `DEBT` only -> *"在本次（`quick`/`deep`）覆盖范围内未发现高风险缺陷，仅剩可选打磨或历史债务记录。"* / *"Within this (`quick`/`deep`) audit, no high-risk defects were found—only optional polish and/or noted existing debt."*
  - Clean pass (zero findings) -> *"在本次（`quick`/`deep`）覆盖范围内，已完整核查的维度整体健康，未发现高风险结构或正确性问题。"* / *"Within this (`quick`/`deep`) audit, covered dimensions are healthy with no high-risk issues found."*
- **`change` mode**:
  - Any `P0` -> *"先别合..."* / *"Not ready to ship..."*
  - No `P0`, has `P1` -> *"能合，但建议先处理..."* / *"Can ship after these should-fix items..."*
  - No `P0`/`P1`, has `ARCH` -> lead with structural convergence above.
  - No `P0`/`P1`/`ARCH`, has `SPEC` -> *"改动本身未发现明确缺陷，但有几处业务预期建议合并前确认。"* / *"No confirmed defects in the diff, but confirm these product expectations before merging."*
  - No `P0`/`P1`/`ARCH`/`SPEC`; `P2` and/or `DEBT` only -> *"本次改动可以合，仅剩可选打磨或顺带记下的未改动老问题。"* / *"This change can ship; only optional polish and/or untouched pre-existing issues remain."*
  - Clean pass (zero findings) -> *"在本次改动覆盖范围内，可以合，未发现明显问题。"* / *"Within the reviewed change scope, ready to ship; no issues found."*

## Mode-Specific Closing Prompts (Match Active Report Language)

Always match the user's active report language (Chinese or English). Render the closing prompt as a clean bulleted command menu—**omit menu items for categories absent from the report** (for instance, omit `apply ARCH-1` when there are no `ARCH` findings, or `confirm SPEC-1` when there are no `SPEC` findings).

- **`change` mode**:
  - When `> 0` P0, `> 0` P1, or `ARCH`:
    - Chinese:
      ```markdown
      **下一步你可以直接回复：**
      - `all` — 应用全部已确认的 🔴阻断 + 🟠建议（不含结构重构、可选打磨、待确认规则、待运行确认项及需人工确认的对外契约删除）
      - `p0` / `p1` / `skip P1-2, apply rest` — 按级别或编号精确选择修复（同样排除需人工确认的对外契约删除与未验证项）
      - `apply ARCH-1` — 单独批准结构重构
      - `confirm SPEC-1: <预期规则>` — 确认业务预期后再决定是否修改
      ```
    - English:
      ```markdown
      **Next steps (reply with a command):**
      - `all` — apply all confirmed 🔴 blocker + 🟠 should-fix items (excludes structural refactors, polish, `SPEC`, `[Needs Runtime Check]` items, and external-contract deletions)
      - `p0` / `p1` / `skip P1-2, apply rest` — apply by severity or exact IDs (same exclusions apply)
      - `apply ARCH-1` — explicitly approve a structural refactor
      - `confirm SPEC-1: <expected rule>` — confirm product expectations before any code edit
      ```
  - When `SPEC` only (no `P0`/`P1`/`ARCH`):
    - Chinese:
      ```markdown
      **下一步你可以直接回复：**
      - `confirm SPEC-1: <预期规则>` — 确认业务预期后再决定是否修改（若实现与预期不一致，我会在改代码前再次请你批准）
      ```
    - English:
      ```markdown
      **Next steps (reply with a command):**
      - `confirm SPEC-1: <expected rule>` — confirm the product expectation first; I will ask for explicit approval before editing if behavior diverges
      ```
  - When `P2`-only, `DEBT`-only, or clean pass (no `P0`/`P1`/`ARCH`/`SPEC`): `P2`-only -> offer applying explicit IDs (e.g., `apply P2-1` / `可选回复 apply P2-1 定向打磨`); `DEBT`-only / clean pass -> close with a concise one-line status note (no edit menu needed).
- **`feature` mode** (read-only first; when findings exist):
  - When `> 0` P0, `> 0` P1, or `ARCH`:
    - Chinese:
      ```markdown
      **下一步你可以直接回复：**
      - `all` — 应用全部已确认的 🔴阻断 + 🟠建议（不含结构重构、可选打磨、待确认规则、待运行确认项及需人工确认的对外契约删除）
      - `p0` / `p1` / `skip P1-2, apply rest` — 按级别或编号精确选择修复（同样排除需人工确认的对外契约删除与未验证项）
      - `apply ARCH-1` — 单独批准结构重构
      - `confirm SPEC-1: <预期规则>` — 确认业务预期后再决定是否修改
      - `tests` — 只补缺失的回归测试
      - `checklist` — 导出可执行整改清单
      ```
    - English:
      ```markdown
      **Next steps (reply with a command):**
      - `all` — apply all confirmed 🔴 blocker + 🟠 should-fix items (excludes structural refactors, polish, `SPEC`, `[Needs Runtime Check]` items, and external-contract deletions)
      - `p0` / `p1` / `skip P1-2, apply rest` — apply by severity or exact IDs (same exclusions apply)
      - `apply ARCH-1` — explicitly approve a structural refactor
      - `confirm SPEC-1: <expected rule>` — confirm product expectations before any code edit
      - `tests` — add missing regression tests only
      - `checklist` — export an actionable remediation checklist
      ```
  - When `SPEC` only (no `P0`/`P1`/`ARCH`):
    - Chinese:
      ```markdown
      **下一步你可以直接回复：**
      - `confirm SPEC-1: <预期规则>` — 确认业务预期后再决定是否改代码或补测试
      - `checklist` — 导出待确认问题清单
      ```
    - English:
      ```markdown
      **Next steps (reply with a command):**
      - `confirm SPEC-1: <expected rule>` — confirm the product expectation before changing code or adding tests
      - `checklist` — export the open product questions
      ```
  - When `P2`-only, `DEBT`-only, or clean pass (no `P0`/`P1`/`ARCH`/`SPEC`): `P2`-only -> offer applying explicit IDs (e.g., `apply P2-1`); `DEBT`-only / clean pass -> close with a concise one-line status note (no edit menu needed).
- **`project` mode** (read-only audit; never offer unrestricted repo-wide `all`; omit `fix P0-1, P1-2` / `p0` when no confirmed `P0`/`P1` exist; omit `confirm SPEC-1` when no `SPEC` findings exist; on clean pass with no roadmap/SPEC items, close with a concise read-only status line instead of inapplicable menu items; in `--terse`, reference findings/priorities rather than an omitted roadmap):
  - Chinese:
    ```markdown
    **下一步你可以直接回复（本次为只读体检，未改动任何文件）：**
    - `fix P0-1, P1-2`（或 `p0`）— 按明确编号或只修已确认阻断项，分批定向修复并验证（不提供整仓一键 `all`）
    - `/strict-review feature <热点模块>` — 针对某个高风险模块做端到端深挖
    - `checklist` — 将选定的路线图条目导出为可执行整改清单
    - `confirm SPEC-1: <预期规则>` — 锁定待确认业务预期后再决定是否修改（仅报告含 `SPEC` 时保留，否则省略）
    ```
  - English:
    ```markdown
    **Next steps (read-only audit; no files were modified):**
    - `fix P0-1, P1-2` (or `p0`) — apply targeted fixes by explicit ID or confirmed blockers only, batched with verification (no unrestricted repo-wide `all`)
    - `/strict-review feature <hotspot>` — drill into any top hotspot end-to-end
    - `checklist` — turn selected roadmap items into an actionable remediation checklist
    - `confirm SPEC-1: <expected rule>` — lock product expectations before any edit (include ONLY when `SPEC` findings exist)
    ```

## Chinese Template

Include only the sections and mode-specific blocks that apply.

```markdown
> ### 审查结论：<按模式与覆盖范围给出直白结论 + 最大问题>
>
> **总览**：<X> 个阻断 · <Y> 个建议 · <Z> 个结构建议 · <W> 个待确认 · <N> 处打磨（如存在 `DEBT` 追加：· <M> 处历史问题）
> **建议优先**：<一句话指出最先处理哪一项，无术语>

| 编号 | 级别 | 一句话问题 | 位置 | 状态 |
| :--- | :--- | :--- | :--- | :--- |
| `P0-1` | 🔴 阻断 | <场景 + 后果> | `path/to/file:12-30` | 已核代码 |
| `P1-1` | 🟠 建议 | <场景 + 后果> | `path/to/file:45-62` | 已核代码 |
| `ARCH-1` | 🟣 结构 | <结构问题一句话> | `path/to/file:10-80` | 已核代码 |
| `SPEC-1` | 🔵 待确认 | <待确认规则一句话> | `path/to/file:80-95` | 待业务确认 |

### 功能地图（仅 feature 模式；多流程可分条列出并标出分支/异常路径）
- **流程 1**：入口 -> 页面/组件 -> 接口 -> 服务 -> 存储/缓存 -> 异步任务 -> 界面状态
  - 节点状态标注：`已核代码` / `推断` / `未找到` / `外部仓库或服务（仅审本地调用契约）`
- **共享状态与隐式触发**（如有）：核心状态读写方、钩子/事件/异步回调

### 风险总览（仅 project 模式；每个维度独立一行，每行必须带 file:line 锚点，否则标“未覆盖”）
| 维度 | 状态 | 依据 |
| :--- | :--- | :--- |
| 架构 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| 正确性 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| 安全 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| 数据与状态 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| 性能 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| 测试 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| 可运维性 | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖 | <简要事实 + `path/to/file:line`> |
| UI/UX | 健康 / 关注 / 高风险 / 阻塞 / 未覆盖（无界面代码时必须标 `未覆盖`） | <简要事实 + `path/to/file:line`，无界面代码写“无界面代码”> |

### 🔴 阻断项（必须修）

#### `P0-1` <什么场景下会发生什么>
`path/to/file:12-30` · 已核代码

> **问题与影响**：<1–2 句讲清触发条件、直接后果与受影响方；首次出现术语附直白解释，需要时再加简短类比。>

- **怎么改**：<具体修复动作>
- **怎么验**：<命令、测试或操作步骤>

---

### 🟠 建议处理（建议修）

#### `P1-1` <什么场景下会发生什么>
`path/to/file:45-62` · 已核代码（或：已运行验证 / 待运行确认）

> **问题与影响**：<1–2 句讲清影响与遗漏代价。>

- **怎么改**：<具体修复动作>
- **怎么验**：<命令、测试或操作步骤>

---

### 🟣 结构建议

- **`ARCH-1` <结构硬伤一句话（如补丁堆叠 / 多头管理 / 多余中间层 / 可整块退场的旧模块）>**（`path/to/file:10-80`）
  - **现状**：<当前结构问题与演化阻力>
  - **建议**：<收敛、折叠、整块删除或替换核心的具体路径>

### 🔵 待确认业务规则

- **`SPEC-1` <需要产品/业务方拍板的问题>**（`path/to/file:80-95`）
  - 代码当前<这样处理>，但仓库里没有文档或测试说明预期规则，需确认是否符合业务约定。

### 建议整改路线图（仅 project 模式）
1. **立即止血**：...
2. **短期加固**：...
3. **结构收敛**：...

### ⚪ 顺手优化与补充信息

- **可选打磨**：`P2-1` <一句话建议>（`path/to/file:70-75`）
- **未改动的老问题**（非 `change` 模式写 **范围外的历史问题**；无则省略）：`DEBT-1` <一句话说明>（`other/file.ext:10`）
- **覆盖情况**：
  - **比较基线**（仅 `change` 模式）：`<base> -> <tip>`（`<实际执行的 diff/PR 命令>`），如有截断或不可读文件须写明
  - **审查深度**（仅 `project` 模式）：`quick` / `deep`（如因无子代理降级须注明）
  - **端到端旅程**（仅 `project` 模式）：<本次抽查的 1–3 条核心用户路径>
  - **已覆盖**：<审了哪些流程、子系统或文件>
  - **未覆盖 / 排除**：<没审到什么、为什么没审——如外部仓库、生成代码、降级、超出预算或截断>

<插入对应模式与语言的 Closing Prompt>
```

## English Skeleton

Include only the sections and mode-specific blocks that apply.

```markdown
> ### Bottom line: <plain-language mode conclusion qualified by coverage + biggest issue>
>
> **Overview**: <X> blocker · <Y> should fix · <Z> architecture · <W> confirm · <N> polish (if `DEBT` exists, append: · <M> debt)
> **First thing to fix**: <one plain sentence, no jargon>

| ID | Level | Summary | Location | Status |
| :--- | :--- | :--- | :--- | :--- |
| `P0-1` | 🔴 Blocker | <scenario + consequence> | `path/to/file:12-30` | checked against source |
| `P1-1` | 🟠 Should fix | <scenario + consequence> | `path/to/file:45-62` | checked against source |
| `ARCH-1` | 🟣 Architecture | <one-line structural issue> | `path/to/file:10-80` | checked against source |
| `SPEC-1` | 🔵 Confirm | <one-line rule question> | `path/to/file:80-95` | needs product confirmation |

### Feature map (feature mode only; one chain per key flow with branch/error paths)
- **Flow 1**: Entry -> UI/Client -> API -> Service -> Data/Cache -> Async -> UI State
  - Node status: `checked` / `inferred` / `unknown` / `external contract only`
- **Shared state & implicit triggers** (if any): canonical writers/readers, hooks/events/async callbacks

### Risk profile (project mode only; one row per dimension; every rated row requires a file:line anchor)
| Dimension | Rating | Evidence |
| :--- | :--- | :--- |
| Architecture | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| Correctness | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| Security | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| Data & State | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| Performance | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| Testing | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| Operability/Release | Healthy / Watch / At Risk / Critical / Not Covered | <brief fact + `path/to/file:line`> |
| UI/UX | Healthy / Watch / At Risk / Critical / Not Covered (MUST be `Not Covered` when no UI exists) | <brief fact + `path/to/file:line`, or "No UI code"> |

### 🔴 Must fix (blockers)

#### `P0-1` <scenario + consequence>
`path/to/file:12-30` · checked against source

> **What happens & impact**: <1–2 plain sentences on trigger condition, direct consequence, and affected callers/users.>

- **How to fix**: <concrete action>
- **How to verify**: <command, test, or manual steps>

---

### 🟠 Should fix

#### `P1-1` <scenario + consequence>
`path/to/file:45-62` · checked against source (or: verified by running / needs runtime check)

> **What happens & impact**: <1–2 plain sentences on impact and risk.>

- **How to fix**: <concrete action>
- **How to verify**: <command, test, or manual steps>

---

### 🟣 Structural suggestions

- **`ARCH-1` <one-line structural flaw (e.g., symptom-patch pileup / split truth / collapsible layers / legacy subsystem to cut)>** (`path/to/file:10-80`)
  - **Current**: <structural failure mode and why patching keeps adding friction>
  - **Suggested**: <concrete path to replace the core, collapse layers, or cut and converge>

### 🔵 Needs product confirmation

- **`SPEC-1` <question for product/business owners>** (`path/to/file:80-95`)
  - The code currently does <X>, with no doc or test confirming whether this is intended.

### Remediation roadmap (project mode only)
1. **Immediate**: ...
2. **Short-term**: ...
3. **Structural**: ...

### ⚪ Polish & notes

- **Optional polish**: `P2-1` <one-line suggestion> (`path/to/file:70-75`)
- **Pre-existing, untouched** (`feature`/`project`: **Out-of-scope existing issues**; omit if none): `DEBT-1` <one-line note> (`other/file.ext:10`)
- **Coverage**:
  - **Baseline** (`change` mode only): `<base> -> <tip>` (`<exact resolved diff/PR command>`) and any truncation/unreadable gaps
  - **Depth** (`project` mode only): `quick` / `deep` (note if degraded due to no subagents)
  - **Journeys** (`project` mode only): <1–3 end-to-end user journeys audited>
  - **Reviewed**: <flows, subsystems, or files audited>
  - **Not reviewed / Excluded**: <gaps, external repos, generated/vendor code, degraded scope, or out-of-budget areas + reason>

<Insert matching Closing Prompt>
```

## Bad vs Good

**Bad**:

> **P1-1 多屏同看的美股全天分段均价（multi-vwap-segment-*）缺少单元测试保护** `[Verified: static-trace]` — `src/quote/multi-vwap-segment.ts:41-88`
>
> **会发生什么**：...
> **为什么会这样**：...
> **影响谁**：...
> **怎么修**：...
> **证据**：...
> **怎么验证**：...

Why it is bad: it leaks raw internal tags (`[Verified: static-trace]`), leads with a symbol name, and forces the reader through a 6-row form wall that repeats the same point three times while burying the file location near the bottom.

**Good**:

> #### `P1-1` 多屏同看的均价线改了，但没有测试兜底
> `src/quote/multi-vwap-segment.ts:41-88` · 已核代码
>
> > **问题与影响**：现有测试只覆盖单屏场景；以后有人再动跨交易时段的分段均价（`multi-vwap-segment-*`）逻辑时，算错了也不会报警，首页会悄悄显示错误均价。
>
> - **怎么改**：补 1 组多屏 + 跨时段单测，至少覆盖开盘、午休、收盘三个边界。
> - **怎么验**：运行 `npm test -- multi-vwap-segment`，确认新用例在旧实现上失败、在新实现上通过。

Why it is good: ID, scenario headline, file location, and verification state sit cleanly at the top for instant scanning; the impact block explains the consequence once without repetition; and fix + verification form a compact two-line action list.

## Terse Mode (`--terse`)

When the user passes `--terse` / `terse`:
- Keep ONLY:
  1. Top conclusion card (`>` blockquote with plain-language conclusion, counts, and top priority);
  2. Overview table (`编号 | 级别 | 一句话问题 | 位置 | 状态` / `ID | Level | Summary | Location | Status`) — for any deletion finding, append `(可安全清理)` / `(删前需人工确认)` (EN: `(safe to delete)` / `(confirm before deleting)`) directly in the Summary or Status cell so safety warnings are never hidden; when only `P2`/`DEBT` findings exist, keep compact one-line `P2`/`DEBT` bullets with `path:line` instead of dropping them;
  3. One-line **覆盖情况 / Coverage** note (baseline, exclusions, or gaps—and in `project` mode, a compact risk-dimension summary with `file:line` anchors, which explicitly overrides the 8-row `project` table in `--terse`);
  4. The matching **Closing Prompt** (kept to compact bulleted commands; in `project` `--terse`, reference findings/priorities rather than an omitted roadmap).
- Skip expanded per-finding detail blocks unless the user asks to expand a specific ID.

## Final Checklist

Before sending, verify:

- [ ] Opening conclusion card matches the active mode, qualifies scope when coverage is partial/degraded, has no `Verdict`, `P0/P1/P2`, or symbol opener, and includes counts + top priority.
- [ ] Overview table appears whenever `P0`, `P1`, `ARCH`, or `SPEC` findings exist (and is omitted otherwise; in `--terse`, `P2`/`DEBT`-only reports still list compact one-line bullets with `path:line`).
- [ ] Every `P0`/`P1` finding uses the 3-layer block (`ID` + scenario headline, `path:line · status` metadata line, impact blockquote, fix + verify bullets) separated by `---` (unless `--terse`).
- [ ] No raw internal labels (`[Lens X]`, `[Verified: ...]`, internal rubric headings) appear in user-facing text, and deletion findings state their translated deletion-safety check (`可安全清理` / `删前需人工确认`, including inside `--terse` table cells).
- [ ] Terms are explained on first use; analogies are optional and never patronizing.
- [ ] Empty finding sections are omitted; `⚪` footer always includes honest **覆盖情况 / Coverage** (`已覆盖` and `未覆盖 / 排除` for `feature`/`project`; `比较基线` and gaps for `change`), and `project` uses one row per dimension with mandatory `file:line` anchors (or `未覆盖` / `Not Covered`), except `--terse`'s compact risk summary.
- [ ] Closing prompt matches the active mode and report language, omits commands for absent finding categories (and drops inapplicable edit/roadmap menus on clean-pass / `DEBT`-only reports).
