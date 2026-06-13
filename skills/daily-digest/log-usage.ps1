$projectDir = if ($env:CLAUDE_PROJECT_DIR) { $env:CLAUDE_PROJECT_DIR } else { Get-Location }
$logPath = Join-Path $projectDir "skills\daily-digest\.usage-log"
$timestamp = Get-Date -Format 'o'
Add-Content -Path $logPath -Value $timestamp