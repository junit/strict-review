# Strict Review

[English](./README.md) | [简体中文](./README.zh-CN.md)

[![CI](https://github.com/junit/strict-review/actions/workflows/ci.yml/badge.svg)](https://github.com/junit/strict-review/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)

> **面向 AI 编程代理的架构优先、证据驱动代码与设计审查技能——带显式覆盖率核算、证伪门控与直白可读报告。**

`strict-review` 是一个**仅手动触发**的 [Agent Skill](https://agentskills.io)，将你的 AI 编程代理转化为严格、只读的工程与设计审查员，原生支持三大一等模式：**`feature`（功能端到端审查）**、**`project`（整仓架构与风险体检）** 和 **`change`（变更/分支/PR 审查）**。

兼容 Claude Code、OpenAI Codex、Pi、Factory、Antigravity (AGY)、Warp/Oz 以及所有读取 `~/.agents/skills` 的代理运行时。

---

## 为什么做 Strict Review？

泛化的“帮我 review 一下代码”提示词往往只盯代码风格、漏掉跨层契约缺陷、凭记忆臆测框架行为、在大 diff 下静默漏审，或者未经确认就直接改文件。

`strict-review` 通过固定流水线解决这些问题：

- **仅手动触发（安全不误触）**：在 `SKILL.md` 中声明 `disable-model-invocation: true`，在 `agents/openai.yaml` 中声明 `allow_implicit_invocation: false`，绝不在日常开发对话中自动接管。
- **只读、真实用户与一线运维立场**：穿透“表面跑通”的假象，站在真实用户与一线运维视角，揪出所有破坏实际正确性、制造使用与治理摩擦、以及拖累系统演进的结构性硬伤。
- **干净上下文、严格只读审查**：默认派发无编写历史包袱的只读子代理；也支持 `--cross` 显式调用异构模型家族的强隔离只读运行器（Claude `--tools` 白名单 + `--setting-sources user`；Codex 隔离 MCP/联网/记忆/规则），带前置连通性/鉴权检查、失败不静默降级，并在审非工作区 diff 时基于被审快照核验。
- **四阶段、四透镜 MECE 审查标准**：
  1. **架构与契约基线**：评判代码行前先追踪调用方、双向兼容性、同类先例与 ADR/PRD。
  2. **四维正交透镜**：① 正确性、状态、韧性与安全（隐式状态机、部分成功、多源对账、故障放大）；② 架构、数据模型、算法、可运维性与治理（隐式因果链、缺抽象/错抽象、单一真值源）；③ 必要性、“表面跑通”假象与测试真实度（活入口可达性、间接层折叠）；④ 代码清晰度与真实用户摩擦（UI、API、CLI 与工作流）。
  3. **同类横向排查（Peer Sweep）**：发现系统性问题后扫描同级模块（`change` 模式额外核查不对称改动）；将未改动的老问题归入 `DEBT`，不混入当前改动。
  4. **证伪门控（Falsification Gate）**：主动尝试反证每个候选缺陷，配合 **Scope-fit 与信噪比纪律**过滤不适用目标形态的教科书噪音；明确区分静态溯源确认、运行验证与待运行确认（未验证项严禁标为 `P0`）；严格区分待业务确认规则（`SPEC`）与明确技术缺陷。
- **强制直白改写门控**：内部审查 schema 绝不直接裸抛给用户（汇总期完成跨切片根因合成，删除建议同步翻译安全提示）。最终报告以结论卡片、5 秒总览表、三层精炼问题块与诚实的**覆盖情况**收尾（自动匹配中文或英文）。
- **审批后修改护栏**：审查阶段严格只读。用户批准后，批量指令（`all`、`p0`、`p1`、`skip ..., apply rest`）仅应用已确认的 `P0` + `P1`——排除 `P2`、`ARCH`、`SPEC`、待运行确认项及需人工确认的对外契约删除；`change` 会校验精确被审 `<tip>` SHA 与干净工作区，并在 `--staged` 编辑后提醒重新 `git add`；`project` 体检期保持只读，仅在用户明确指定编号或 `p0` 时按同一套护栏分批定向修复（不提供整仓一键 `all`）。

---

## 三大一等审查模式

| 模式 | 适用场景 | 典型输入 |
| :--- | :--- | :--- |
| **`feature`** | 端到端审计现有功能（无论是否有 Git diff） | 功能名称、行为描述、入口或模块目录 |
| **`project`** | 整仓架构健康度体检、8 维度风险画像与三阶段整改路线图（只读体检；支持按编号定向修复） | 项目路径、关注点与深度（`--quick` / `--deep`） |
| **`change`** | 提交或合并前的代码变更审查 | `--staged`、工作区改动、commit SHA、`ref...HEAD`、`a..b`、分支名或 PR/MR |

支持自然语言意图路由，显式子命令和参数均为可选快捷方式。无参数或目标歧义时会先提一个简短确认问题，不会静默退化成 `git diff`。

---

## 安装

### 方式一：克隆仓库并使用 `manage.sh` 管理软链接（推荐）

```bash
git clone https://github.com/junit/strict-review.git
bash strict-review/manage.sh install
```

查看状态或干净卸载：

```bash
bash strict-review/manage.sh status
bash strict-review/manage.sh uninstall
```

按需指定运行时，或使用 `--force` 替换指向别处的软链接：

```bash
bash strict-review/manage.sh install --runtime agents,claude
bash strict-review/manage.sh install --runtime claude --force
```

#### 支持的运行时

| 运行时标识 | 默认安装路径 | 说明 |
| :--- | :--- | :--- |
| `agents` | `~/.agents/skills/strict-review` | 共享技能目录（Codex、Antigravity/AGY、Warp/Oz 等原生读取） |
| `claude` | `~/.claude/skills/strict-review` | Claude Code |
| `pi` | `~/.pi/agent/skills/strict-review` | Pi |
| `factory` | `~/.factory/skills/strict-review` | Factory |

`manage.sh` 默认安全保守：拒绝覆盖真实目录、普通文件或指向其他路径的软链接（除非显式传入 `--force`）；`uninstall` 仅删除指向本仓库的软链接。可通过环境变量 `STRICT_REVIEW_AGENTS_SKILLS`、`STRICT_REVIEW_CLAUDE_SKILLS`、`STRICT_REVIEW_PI_SKILLS`、`STRICT_REVIEW_FACTORY_SKILLS` 自定义目录。

### 方式二：通过 `skills` CLI 安装

```bash
npx skills add junit/strict-review
```

---

## 使用示例

使用对应运行时的显式调用语法（`/strict-review`、`$strict-review` 或 `/skill:strict-review`）：

```text
# feature 模式 —— 端到端审功能或模块
/strict-review 审一下登录和鉴权链路
/strict-review feature checkout src/checkout

# project 模式 —— 整仓只读体检
/strict-review 审一下整个项目 --quick
/strict-review project . --deep

# change 模式 —— 审暂存区、工作区、分支、提交或 PR
/strict-review 审一下暂存区
/strict-review change origin/main...HEAD
/strict-review 审 PR #42
```

### 可选参数

| 参数 | 作用范围 | 说明 |
| :--- | :--- | :--- |
| `--cross` / `cross` | 全局 | 启用跨模型对抗审查（调用异构模型家族的 `claude` / `codex` 只读运行器） |
| `--ui` / `ui` | 全局 | 启用实时页面 UI/UX 检查（`--cross` + `--ui` 会由父会话先截图再传入） |
| `--terse` / `terse` | 全局 | 精简模式：仅输出结论卡、总览表、一行覆盖情况与操作菜单 |
| `--quick` / `quick` | 仅 `project` | Tier 1 核心热点 + 1–2 条端到端关键旅程 + 横切面扫描 |
| `--deep` / `deep` | 仅 `project` | Tier 1 + Tier 2 子系统 + 2–3 条端到端关键旅程 + 横切面扫描 |

### 审查后的交互指令

报告末尾会按当前模式输出精简指令菜单，由你决定下一步：

- `all` —— 应用全部已确认的 `P0`（阻断）+ `P1`（建议）修复（仅 `change` / `feature` 模式；排除 `P2`、`ARCH`、`SPEC`、待运行确认项及需人工确认的对外契约删除）
- `fix P0-1, P1-2` / `p0` / `p1` / `skip P1-2, apply rest` —— 按具体编号或级别定向修复（适用同一套排除规则；`project` 模式仅支持明确编号或 `p0`，不提供整仓 `all`）
- `apply ARCH-1` —— 单独批准结构重构
- `confirm SPEC-1: <预期规则>` —— 先确认业务预期，再决定是否改动代码
- `tests` —— 只补缺失的回归测试（`feature` 模式）
- `checklist` —— 导出可执行整改清单（`feature` / `project` 模式）

---

## 仓库结构

文件间遵循单一职责契约，避免规则重复与漂移：

```text
strict-review/
├── SKILL.md                          # 意图路由、编排派发与审批后修改护栏
├── agents/
│   └── openai.yaml                   # Codex / OpenAI 技能运行时的显式调用元数据
├── references/
│   ├── review-rubric.md              # 四阶段四透镜审查标准、严重度与内部证据 schema
│   ├── user-report-format.md         # 直白改写门控、中英文报告模板与收尾菜单
│   ├── feature-review.md             # feature 模式索引发现、功能地图与纵向切分
│   ├── project-review.md             # project 模式风险预算、端到端旅程与风险总览
│   ├── change-review.md              # change 模式基线解析与 diff 审查规范
│   └── cross-model.md                # 跨模型预检、只读运行器配置与临时文件清理
├── manage.sh                         # 兼容 Bash 3.2+ 的多运行时软链接管理脚本
└── tests/
    ├── manage.test.sh                # manage.sh 回归测试集
    └── validate-skill.py             # 严格元数据与 Markdown 链接校验器
```

---

## 开发与测试

```bash
bash -n manage.sh tests/manage.test.sh
bash tests/manage.test.sh
shellcheck manage.sh tests/manage.test.sh
python3 tests/validate-skill.py --self-test
python3 tests/validate-skill.py
```

参与贡献请参阅 [CONTRIBUTING.md](./CONTRIBUTING.md)。

## 开源协议

[MIT](./LICENSE)
