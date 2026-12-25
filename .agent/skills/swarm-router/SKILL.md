---
name: swarm-router
description: Swarm coordinator: Fast-Path, T1-T3 routing, warm reuse, fallback.
---

# Swarm Router (`/swarm-router`)
Use `AGENTS.md` tables; else:
- `TIER_LOW` = `gemini-4-argon-low` (fb: `claude-sonnet-5-5-low` or `gemini-3.8-flash-low`)
- `TIER_ARCHITECT` = `gemini-4-hydrogen-high` (fb: `claude-sonnet-5-5-medium`)
- `TIER_CODER` = `gemini-4-neon-high` (fb: `claude-opus-5-5-high`)

1. **Fast-Path (0):** Zero-edit, or <=3 small files (<300L), clear fix, fast check (<100L/filterable) -> 1 pass (read->edit+`DONE` board->verify), unless swarm requested.
2. **Bundle (1):** Clear 1-2 code files -> 1 worker: `repro->fix->verify->1L board` (`TIER_LOW` 1-strike->`TIER_CODER` simple; `TIER_CODER` complex). Inline brief rules.
3. **Swarm (`add`):** Disjoint (`share` editors, `inherit` rest): board->`TIER_LOW` async; >100L tests->`test-runner` (<=15L/fail `#seq`); RCA/design->`TIER_ARCHITECT`; heavy code->`TIER_CODER`.
4. **Warm/Guard:** Reuse T1 via `@mention` (5-6t cap, kill on end). No T1 retry (warm: `model` then kill/revert; cold: `add`). Stall w/o `[done]`/`[ERROR]` -> `kill` + 1 fb retry, else report.
