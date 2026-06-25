# Escape With Friends — Claude Code Guide

## Engineering Workflow

- Do not use an unconstrained vibe-coding workflow.
- Treat this project as production software.
- Inspect only the files relevant to the current task.
- State the intended behavior and likely risks before editing.
- Reuse existing architecture before creating new systems.
- Make the smallest coherent set of changes.
- Do not modify unrelated files.
- Add or update regression tests for gameplay-logic changes.
- Run relevant tests and Godot validation after implementation.
- Review the final diff for duplicated logic, dead code, regressions, and unnecessary complexity.
- Report:
  - changed files
  - behavior implemented
  - tests performed
  - known limitations
  - items requiring manual playtesting
- Never claim that graphics, audio, balance, game feel, or fun were validated through headless testing.
- Do not redesign approved gameplay systems unless explicitly requested.
- Preserve a clean Git rollback point before major changes.
- Do not manually edit generated level files when their source generator must be changed instead.
