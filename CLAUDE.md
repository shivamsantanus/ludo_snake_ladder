# CLAUDE.md

## Project plan discipline
- `PROJECT_PLAN.md` is the shared plan doc for this project — the single
  source of truth for what's done, in progress, and next.
- Before starting non-trivial work, read `PROJECT_PLAN.md` to confirm current
  priorities instead of re-deriving them from scratch.
- Update `PROJECT_PLAN.md` in the same turn as the code change it reflects —
  tick items done, add items discovered along the way. Plan and code move
  together, not plan-then-code-later or vice versa. This keeps the user and
  Claude aligned on project state without re-explaining it each session.
- Finished chunks live in `PLAN_ARCHIVE.md` (verbatim history, gotchas, design
  notes). Don't read it at chat start. Search it by chunk title only when a task
  needs that background. Move chunks there when they're finished (see the plan's
  Conventions).

## Nightly auto-save (user rule, 2026-12-20)
- Every day at 23:00 the Windows task "BoardGames auto-commit" runs
  `tool/auto_commit.ps1`: if anything changed and `flutter analyze` is clean
  and `flutter test` passes, it commits everything on the current branch as
  "Auto-save: <date time>" and pushes. If the checks fail it leaves the branch
  alone and pushes a snapshot to `origin/autosave/wip` instead, so no code is
  lost. Log: `%LOCALAPPDATA%\BoardGamesAutosave\autosave.log`.
- So: expect "Auto-save" commits in `git log` between phase commits. They're
  already pushed, so don't rewrite them. Keep secrets and build output in
  `.gitignore`, since the script commits with `git add -A`.
- Register / remove: `powershell -ExecutionPolicy Bypass -File
  tool\auto_commit.ps1 -Register` (or `-Unregister`).
