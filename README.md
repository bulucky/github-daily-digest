# GitHub Daily Digest

Claude Code 插件 —— 一键生成你的 GitHub 每日摘要报告。

## 项目结构

```
gitHub-daily-digest/
├── .claude-plugin/
│   └── plugin.json                    # 插件清单（名称、版本、作者）
├── skills/
│   └── daily-digest/
│       ├── SKILL.md                   # 技能入口（何时触发、委托给谁）
│       └── log-usage.ps1              # Hook 日志脚本
├── agents/
│   └── github-reporter.md             # 执行代理（怎么干、用什么工具）
├── hooks/
│   └── hooks.json                     # PostToolUse Hook 配置
├── .mcp.json                          # GitHub MCP 服务器连接
├── scripts/
│   └── daily-digest.ps1               # 获取当天日期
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
| **Plugin** | `.claude-plugin/plugin.json` | 打包分发，提供命名空间隔离 | `name`, `version` |
| **Skill** | `skills/daily-digest/SKILL.md` | 入口点：决定何时触发、委托给哪个 Agent | `name`, `description`, `disable-model-invocation` |
| **Agent** | `agents/github-reporter.md` | 执行者：独立上下文，直接调 MCP，有持久记忆 | `model`, `memory`, `permissionMode`, `tools` |
| **Hook** | `hooks/hooks.json` | 事件监听：MCP 工具调用后自动写日志 | `PostToolUse` → `mcp__github__*` |
| **MCP** | `.mcp.json` | 外部数据源：连接 GitHub API | `type: http`, `$env:GITHUB_TOKEN` |

### 设计原则

- **Skill 只管调度**（何时触发、委托给哪个 Agent），不包含执行细节
- **Agent 只管执行**（具体步骤、MCP 调用、输出格式），拥有独立上下文窗口
- **Hook 只管日志**（每次 MCP 调用后写时间戳），与业务逻辑解耦
- **脚本只管日期**（Agent 无法通过 MCP 获取的本地信息），其余全由 Agent 自行完成

## 完整调用链路

```
用户输入 /github-daily-digest:daily-digest
  │
  ├─► Skill 加载进主对话上下文
  │     └─ 指令：「委托 github-reporter Agent 执行」
  │
  ├─► Agent 启动（独立上下文，model: sonnet，memory: local）
  │     │
  │     ├─ 1. Bash(powershell -File scripts/daily-digest.ps1)
  │     │      └─ 获取当天日期 → "2026-06-13"
  │     │
  │     ├─ 2. mcp__github__search_pull_requests
  │     │      query: "author:me state:open"
  │     │      └─► PostToolUse Hook ──► log-usage.ps1 ──► .usage-log ✓
  │     │
  │     ├─ 3. mcp__github__search_pull_requests
  │     │      query: "review-requested:me state:open"
  │     │      └─► PostToolUse Hook ──► log-usage.ps1 ──► .usage-log ✓
  │     │
  │     ├─ 4. mcp__github__search_issues
  │     │      query: "assignee:me state:open"
  │     │      └─► PostToolUse Hook ──► log-usage.ps1 ──► .usage-log ✓
  │     │
  │     ├─ 5. Write(digest-2026-06-13.md) → 项目根目录
  │     │
  │     └─ 6. Write(MEMORY.md) → .claude/agent-memory-local/
  │            └─ 持久记忆：日期、文件、统计数据
  │
  └─► 主对话展示摘要结果给用户
```

### 关键设计决策

**为什么 Agent 直接调 MCP，而不是通过脚本调 `claude -p`？**

```
❌ 错误方式：Agent → pwsh → 脚本 → claude -p → MCP
                                          └─ Hook 看不到（子进程新会话）

✅ 正确方式：Agent → mcp__github__search_pr  ── Hook ✓
             Agent → mcp__github__list_issues ── Hook ✓
```

Hook 绑定在当前 Claude Code 会话。嵌套 `claude -p` 开启新会话，Hook 无法穿透。Agent 必须直接调用 MCP 工具。

**为什么 `model: sonnet` 而不是 `haiku`？**

Haiku 理解力不足，会自由发挥（如额外查询 trending repos、commit history）。Sonnet 能严格遵守指令中的 `Constraints` 约束块。

**为什么 `disable-model-invocation: true`？**

摘要生成有副作用（写文件、调外部 API）。不应由 Claude 根据对话内容自动触发，只能由用户显式 `/github-daily-digest:daily-digest` 调用。

**为什么 `memory: local`？**

Agent 的 MEMORY.md 记录每次运行的摘要信息，下次启动时可参考历史。`local` 作用域意味着只在当前项目生效、不提交到 Git。

## 安装与使用

### 前置条件

```powershell
# 1. 设置 GitHub Token 环境变量
[Environment]::SetEnvironmentVariable("GITHUB_TOKEN", "ghp_你的Token", "User")

# 2. 重启终端使环境变量生效
```

### 以插件模式启动

```powershell
cd gitHub-daily-digest
claude --plugin-dir .
```

### 触发摘要

```
/github-daily-digest:daily-digest
```

或自然语言：「帮我生成今天的 GitHub 摘要」

### 输出

- `digest-YYYY-MM-DD.md` — 项目根目录，Markdown 格式报告
- `.claude/agent-memory-local/` — Agent 持久记忆
- `skills/daily-digest/.usage-log` — MCP 调用日志（Hook 自动写入）

## 技术栈

| 技术 | 用途 |
|------|------|
| Claude Code Plugin | 打包分发 |
| Claude Code Skill | 入口调度 |
| Claude Code Agent (sonnet) | 隔离执行 |
| Claude Code Hooks (PostToolUse) | 事件日志 |
| MCP (GitHub) | 外部数据 |
| PowerShell | 本地脚本 |

## 许可证

MIT
