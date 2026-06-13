# ============================================================
# GitHub Daily Digest — 使用 Claude Code + GitHub MCP
# 生成你当天的 GitHub 动态摘要
# ============================================================
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# --- 强制 UTF-8 编码（解决 Windows 中文乱码） ---
[Console]::InputEncoding  = [Text.Encoding]::UTF8
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.UTF8Encoding]::new()

# --- 配置 ---
$Date = Get-Date -Format "yyyy-MM-dd"
$OutputFile = "digest-$Date.md"

# --- 提示词 ---
$Prompt = @"
你已连接 GitHub MCP 服务器，可以使用 GitHub 相关工具。
请完成以下任务并用中文输出：

1. 查询我创建的、当前处于 open 状态的 Pull Request
2. 查询我被请求作为 reviewer 的 Pull Request
3. 查询分配给我的、处于 open 状态的 Issues

将结果整理为一份 Markdown 报告，格式如下：

## 🗓️ GitHub 每日摘要 — $Date

### 🔀 我的 PR（open 状态）
- 列出每个 PR 的标题、仓库、创建时间、状态

### 👀 待我审查
- 列出每个 PR 的标题、作者、仓库

### 📝 我的 Issues
- 列出每个 Issue 的标题、仓库、标签

如果没有结果，写「今日无事 😌」即可。
"@

# --- 执行 ---
# Write-Host "正在生成每日摘要..."
# $Prompt | claude -p --max-turns 10 --output-format text | Out-File -FilePath $OutputFile -Encoding UTF8

# Write-Host "摘要已保存至: $OutputFile"
Write-Output $Date $OutputFile $Prompt
