---
name: daily-digest
description: Generate a daily GitHub activity summary with open PRs, pending reviews, and assigned issues. Use when the user asks for a daily digest, GitHub summary, today's report, standup notes, or project status overview.
disable-model-invocation: true
---

# GitHub Daily Digest

Generate a summary of your GitHub activity for today.

## Live Context

- 今天日期: `!powershell -Command "Get-Date -Format 'yyyy-MM-dd'"`
- 最近一次摘要: `!powershell -Command "if (Test-Path digest-*.md) { Get-ChildItem digest-*.md | Sort-Object
  LastWriteTime -Descending | Select-Object -First 1 | ForEach-Object { $_.Name + ' (' +
  $_.LastWriteTime.ToString('HH:mm') + ')' } } else { '无' }"`


## Script Reference

The main logic lives in the PowerShell script below:
@scripts/daily-digest.ps1

## Instructions

When invoked:
1. Run the PowerShell script: `.\scripts\daily-digest.ps1`
2. After the script completes, read and summarize the generated file
