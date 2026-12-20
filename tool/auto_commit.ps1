# Nightly auto-save (user request, 2026-12-20): "auto commit every day around
# 11pm if everything's in line, so that no code will be lost".
#
# Run by the Windows scheduled task "BoardGames auto-commit" (daily 23:00,
# only while the user is logged on). Register / remove it with:
#   powershell -ExecutionPolicy Bypass -File tool\auto_commit.ps1 -Register
#   powershell -ExecutionPolicy Bypass -File tool\auto_commit.ps1 -Unregister
# Try it by hand any time:
#   powershell -ExecutionPolicy Bypass -File tool\auto_commit.ps1
#
# What it does:
#   1. Nothing changed (tracked or new, .gitignore respected) -> nothing.
#   2. A merge / rebase / cherry-pick is half done -> nothing (logged).
#   3. `flutter analyze` clean AND `flutter test` passing ->
#      commit everything on the current branch ("Auto-save: ...") and push.
#   4. Otherwise the branch is left alone, and a snapshot of the whole working
#      tree is pushed to the `autosave/wip` branch on origin instead (built
#      with a throwaway index, so your branch, index and files are untouched).
# Log: %LOCALAPPDATA%\BoardGamesAutosave\autosave.log
param([switch]$Register, [switch]$Unregister)

$ErrorActionPreference = 'Continue'
$TaskName = 'BoardGames auto-commit'
$Repo = Split-Path -Parent $PSScriptRoot

if ($Register) {
    $script = Join-Path $PSScriptRoot 'auto_commit.ps1'
    schtasks /Create /F /TN $TaskName /SC DAILY /ST 23:00 `
        /TR "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`""
    exit $LASTEXITCODE
}
if ($Unregister) {
    schtasks /Delete /F /TN $TaskName
    exit $LASTEXITCODE
}

$LogDir = Join-Path $env:LOCALAPPDATA 'BoardGamesAutosave'
New-Item -ItemType Directory -Force $LogDir | Out-Null
$Log = Join-Path $LogDir 'autosave.log'
function Write-Log([string]$msg) {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $msg" | Out-File -Append -Encoding utf8 $Log
}

# Runs a command line through cmd so native stderr can't trip PowerShell 5.1;
# returns its exit code and appends its output to the log.
function Invoke-Logged([string]$cmdline) {
    $out = Join-Path $LogDir 'last_step.txt'
    cmd /c "$cmdline > `"$out`" 2>&1"
    $code = $LASTEXITCODE
    Get-Content $out -Tail 15 | Out-File -Append -Encoding utf8 $Log
    return $code
}

Set-Location $Repo
Write-Log "---- auto-save in $Repo"

$status = git status --porcelain
if (-not $status) { Write-Log 'nothing changed; done'; exit 0 }

$gitDir = git rev-parse --git-dir
foreach ($marker in 'MERGE_HEAD', 'rebase-merge', 'rebase-apply', 'CHERRY_PICK_HEAD') {
    if (Test-Path (Join-Path $gitDir $marker)) {
        Write-Log "a $marker is in progress; skipped"
        exit 0
    }
}

$branch = git rev-parse --abbrev-ref HEAD
$stamp = Get-Date -Format 'yyyy-MM-dd HH:mm'

Write-Log 'flutter analyze...'
$analyze = Invoke-Logged 'flutter analyze'
$tests = 1
if ($analyze -eq 0) {
    Write-Log 'flutter test...'
    $tests = Invoke-Logged 'flutter test'
}

if ($analyze -eq 0 -and $tests -eq 0 -and $branch -ne 'HEAD') {
    git add -A
    git commit -q -m "Auto-save: $stamp" -m "Nightly auto-commit (tool/auto_commit.ps1): analyze clean, all tests passed."
    if ($LASTEXITCODE -ne 0) { Write-Log 'commit failed'; exit 1 }
    Write-Log "committed on $branch"
    $upstream = git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>$null
    if ($upstream) {
        $code = Invoke-Logged 'git push'
    } else {
        $code = Invoke-Logged "git push -u origin $branch"
    }
    if ($code -eq 0) { Write-Log 'pushed' } else { Write-Log 'push FAILED (commit is kept locally)' }
    exit 0
}

# Checks failed (or detached HEAD): keep the branch as it is, but put a
# snapshot of every file on origin/autosave/wip so nothing is lost.
$why = if ($analyze -ne 0) { 'analyze has issues' } elseif ($tests -ne 0) { 'tests failed' } else { 'detached HEAD' }
Write-Log "not committing on ${branch}: $why; pushing a snapshot to autosave/wip"
$tmpIndex = Join-Path $LogDir 'snapshot.index'
Copy-Item (Join-Path $gitDir 'index') $tmpIndex -Force
$env:GIT_INDEX_FILE = $tmpIndex
git add -A
$tree = git write-tree
Remove-Item Env:GIT_INDEX_FILE
Remove-Item $tmpIndex -Force
$head = git rev-parse HEAD
$snap = git commit-tree $tree -p $head -m "WIP snapshot: $stamp on $branch ($why)"
if (-not $snap) { Write-Log 'snapshot failed'; exit 1 }
$code = Invoke-Logged "git push -f origin ${snap}:refs/heads/autosave/wip"
if ($code -eq 0) { Write-Log "snapshot $snap pushed to autosave/wip" } else { Write-Log 'snapshot push FAILED' }
exit 0
