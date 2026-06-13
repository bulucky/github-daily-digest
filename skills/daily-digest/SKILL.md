---
name: daily-digest
description: Generate a daily GitHub activity summary with open PRs, pending reviews, and assigned issues. Use when the user asks for a daily digest, GitHub summary, today's report, standup notes, or project status overview.
disable-model-invocation: true
---

# GitHub Daily Digest

## Instructions
Delegate to the **github-reporter** agent to generate today's GitHub activity summary. The agent will:
1. Run `.\scripts\daily-digest.ps1`
2. Read and summarize the generated file

Present the agent's results to the user.