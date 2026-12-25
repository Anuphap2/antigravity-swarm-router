# Antigravity Swarm Router
Default-Low, Escalate-High: Two-Tier Fast-Path, Quota Isolation, Warm/Async.

## Models
Edit IDs here only (mirror `model:` in `.agent/skills/*/SKILL.md` if needed). Check: `swarm{action:"models",all:true}`.

| Tier | Var | Model ID | Skills / Scope |
|---|---|---|---|
| T1 | `TIER_LOW` | `gemini-4-argon-low` | `board-updater`, `test-runner` (boards, summaries, verbose tests) |
| T2 | `TIER_ARCHITECT` | `gemini-4-hydrogen-high` | `system-architect` (design, DB, RCA, line-range split) |
| T3 | `TIER_CODER` | `gemini-4-neon-high` | `deep-coder` (refactors, algorithms, concurrency/perf, review) |

### Fallback Pool (`<20%`/exhausted -> `swarm{action:"model"|"add"}`)
| Tier | Fallback Model | Use |
|---|---|---|
| `TIER_LOW` | `claude-sonnet-5-5-low` or `gemini-3.8-flash-low` | Non-Gemini |
| `TIER_ARCHITECT` | `claude-sonnet-5-5-medium` | Design/RCA |
| `TIER_CODER` | `claude-opus-5-5-high` | Code/review |

## Routing
1. **Fast-Path Direct (0 spawns):** Zero-edit post, OR <=3 small files (<300L), clear localized fix, fast check (<100L/filterable), no ambiguity/concurrency -> 1 batched pass (read -> edit + `DONE` board -> filtered verify), unless swarm requested.
2. **1-Worker Bundle (1 spawn):** Delegating clear 1-2 code files (no T2->T3) -> 1 worker: `repro->fix->verify->1L board` (`TIER_LOW` 1-strike->`TIER_CODER` simple; `TIER_CODER` complex; `TIER_LOW` board/text). Inline 1L rules in brief (skip `SKILL.md` re-read).
3. **Multi-Step:** Disjoint files (`workspace:"share"` editors; `inherit` rest). `board-updater` async/parallel. Offload >100L/CI suites to `test-runner` (<=15L/fail, `#seq`->`TIER_CODER`). Design/DB/RCA->`TIER_ARCHITECT`; heavy code/perf/review->`TIER_CODER`.
4. **Warm T1:** Reuse 1 T1 via `@mention`; kill/respawn at 5-6 turns & on finish.

## Hygiene, Fail-Fast & Watchdog
- **Context:** Pass `file:start-end`, symbols, criteria, `#seq` (`read_board{seqs:[7]}`) only; no full history/files/logs. `@mention` next actor only.
- **Return:** `@coordinator [done] [OK|FAIL]` + paths + summary/trace, or `[ERROR]` + blocker + target. Zero preamble.
- **1-Strike:** No T1 retry. Warm -> `swarm{action:"model",name,model}` then kill/revert to `TIER_LOW`; cold -> `add` T2/T3.
- **Watchdog:** `status`: `waiting`/stalled w/o `[done]`/`[ERROR]` -> `kill` + 1 Fallback retry (`claude-sonnet-5-5-low` for T1); else stop & report.
