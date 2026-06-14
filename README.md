# GitHub Daily Digest

Claude Code 插件——一键生成你的 GitHub 每日摘要报告。跨平台（Windows / Linux / macOS）。

## 项目结构

```
gitHub-daily-digest/
├── .claude-plugin/
│   └── plugin.json                    # 插件清单（名称、版本、作者）
├── skills/daily-digest/
│   ├── SKILL.md                       # 技能入口（何时触发、委托给谁）
│   └── log-usage.sh                   # Hook 日志脚本（bash）
├── agents/
│   └── github-reporter.md             # 执行代理（怎么干、用什么工具、约束规则）
├── hooks/
│   └── hooks.json                     # PostToolUse Hook 配置
├── .mcp.json                          # GitHub MCP 服务器连接（环境变量引用）
├── scripts/
│   └── daily-digest.sh               # 获取当天日期（bash，跨平台）
├── .claude/
│   └── settings.local.json            # 项目权限配置
└── .gitignore
```

## 架构设计

```
┌──────────────────────────────────────────────────┐
│                  Plugin（包容器）                   │
│  命名空间: /github-daily-digest:xxx               │
│                                                    │
│  ┌────────────┐  ┌──────────┐  ┌──────────────┐  │
│  │   Skill    │  │  Agent   │  │    Hook      │  │
│  │  入口/调度  │  │  执行者   │  │  事件监听     │  │
│  │            │  │          │  │              │  │
│  │ 何时触发?  │→│ 怎么干?  │→│ 干完记日志   │  │
│  │ 交给谁?   │  │ 用什么?  │  │              │  │
│  └────────────┘  └──────────┘  └──────────────┘  │
│                        │                          │
│                        ▼                          │
│                  ┌──────────┐                     │
│                  │   MCP    │                     │
│                  │ 外部数据  │                     │
│                  └──────────┘                     │
└──────────────────────────────────────────────────┘
```

### 各组件职责

| 组件 | 文件 | 职责 | 关键字段 |
|------|------|------|---------|
| **Plugin** | `.claude-plugin/plugin.json` | 打包分发，命名空间隔离 | `name`, `version` |
| **Skill** | `skills/daily-digest/SKILL.md` | 入口点：决定何时触发、委托给哪个 Agent | `name`, `description`, `disable-model-invocation` |
| **Agent** | `agents/github-reporter.md` | 执行者：独立上下文，直接调 MCP，持久记忆 | `model: sonnet`, `memory: local`, `permissionMode: bypassPermissions`, `tools` |
| **Hook** | `hooks/hooks.json` | 事件监听：MCP 调用后自动写日志 | `PostToolUse` → `mcp__github__*` |
| **MCP** | `.mcp.json` | 外部数据源：GitHub API | `${GITHUB_PAT}` 环境变量 |

### 设计原则

- **Skill 只管调度**（何时触发、委托给哪个 Agent），不包含执行细节
- **Agent 只管执行**（具体步骤、MCP 调用、输出格式、约束规则），独立上下文窗口
- **Hook 只管日志**（每次 MCP 调用后写时间戳），与业务逻辑解耦
- **脚本只管日期**（Agent 无法通过 MCP 获取的本地信息），使用 bash 跨平台兼容

## 完整调用链路

```
用户输入 /github-daily-digest:daily-digest
  │
  ├─► Skill 加载进主对话上下文
  │     └─ 指令：「委托 github-reporter Agent 执行」
  │
  ├─► Agent 启动（model: sonnet，memory: local，permissionMode: bypassPermissions）
  │     │
  │     ├─ 1. bash scripts/daily-digest.sh
  │     │      └─ 获取当天日期 → "2026-06-14"
  │     │
  │     ├─ 2. Python 环境（仅按需）
  │     │      ├─ 优先 uv：uv venv → uv pip install → uv run
  │     │      └─ 回退原生：python -m venv → pip install
  │     │
  │     ├─ 3. mcp__github__search_pull_requests × 2
  │     │      "author:me state:open" + "review-requested:me state:open"
  │     │      └─► PostToolUse Hook ──► log-usage.sh ──► .usage-log ✓
  │     │
  │     ├─ 4. mcp__github__search_issues
  │     │      "assignee:me state:open"
  │     │      └─► PostToolUse Hook ──► log-usage.sh ──► .usage-log ✓
  │     │
  │     ├─ 5. Write(digest-YYYY-MM-DD.md) → 项目根目录
  │     │
  │     └─ 6. Write(MEMORY.md) → .claude/agent-memory-local/
  │            └─ 追加一行：日期、PR/Review/Issue 数量
  │
  └─► 主对话展示摘要结果给用户
```

### 关键设计决策

**为什么 Agent 直接调 MCP，而不是通过脚本调 `claude -p`？**

```
❌ 断链：Agent → pwsh → 脚本 → claude -p → MCP
                                    └─ Hook 不可见（新会话）

✅ 贯通：Agent → mcp__github__search_pr  ──► Hook ✓
        Agent → mcp__github__list_issues ──► Hook ✓
```

Hook 绑定在当前 Claude Code 会话。嵌套 `claude -p` 开启新会话，Hook 无法穿透。Agent 必须直接调用 MCP。

**为什么 `model: sonnet` 而不是 `haiku`？**

Haiku 会自由发挥额外操作（trending repos、commit history）。Sonnet 严格遵守 Constraints 块中的否定约束。

**为什么 `disable-model-invocation: true`？**

摘要生成有副作用（写文件、调用外部 API）。只能由用户显式 `/github-daily-digest:daily-digest` 触发。

**为什么 `memory: local`？**

Agent 的 MEMORY.md 记录每次运行摘要，下次启动可参考。`local` 作用域仅当前项目生效，不提交 Git。

**为什么 bash 而不是 PowerShell？**

| | Windows | Linux | macOS |
|--|---------|-------|-------|
| `bash` | ✅ Git Bash（随 Git 安装）| ✅ 原生 | ✅ 原生 |
| `powershell` | ✅ 原生 | ❌ 需安装 pwsh | ❌ 需安装 pwsh |

bash 三端全覆盖。

**Python 环境管理：uv 优先**

```
需要 Python 依赖？
  ├── uv 已安装 → uv venv → uv pip install → uv run
  └── uv 未安装 → python -m venv → pip install → python
```

## 安装与使用

### 前置条件

```powershell
# Windows PowerShell
[Environment]::SetEnvironmentVariable("GITHUB_PAT", "你的GitHub Token", "User")

# Linux / macOS
echo 'export GITHUB_PAT="你的GitHub Token"' >> ~/.bashrc
source ~/.bashrc
```

### 以插件模式启动

```bash
cd gitHub-daily-digest
claude --plugin-dir .
```

### 触发摘要

```
/github-daily-digest:daily-digest
```

### 输出

| 文件 | 位置 | 说明 |
|------|------|------|
| `digest-YYYY-MM-DD.md` | 项目根目录 | Markdown 格式每日报告 |
| `MEMORY.md` | `.claude/agent-memory-local/` | Agent 持久记忆 |
| `.usage-log` | `skills/daily-digest/` | MCP 调用时间戳日志 |

## 安全

- `.mcp.json` 使用 `${GITHUB_PAT}` 环境变量，不硬编码 Token
- `.env` 已加入 `.gitignore`
- `.claude/agent-memory-local/` 已加入 `.gitignore`
- `digest-*.md` 输出文件已加入 `.gitignore`

## 技术栈

| 技术 | 用途 |
|------|------|
| Claude Code Plugin | 打包分发 |
| Claude Code Skill | 入口调度 |
| Claude Code Agent (sonnet) | 隔离执行 |
| Claude Code Hooks (PostToolUse) | 事件日志 |
| MCP (GitHub) | 外部数据源 |
| Bash | 跨平台脚本 |
| uv (可选) | Python 依赖管理 |

## 许可证

MIT
