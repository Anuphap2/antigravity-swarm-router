# Antigravity Swarm Router
Default-Low, Escalate-High: Ask-First Model Selection, Two-Tier Fast-Path, Quota Isolation, Warm/Async.

## Models (Ask-First / Dynamic)
Default is `ask` (never hardcode unavailable IDs). Before spawning, if any tier is `ask` or missing from `swarm{action:"models",all:true}` (and not given in the user's prompt), run `swarm{action:"models",all:true}` and **ask the user** to pick `TIER_LOW`, `TIER_ARCHITECT`, and `TIER_CODER` from live available models (or pin IDs in this table to skip asking).

| Tier | Var | Model ID | Skills / Scope |
|---|---|---|---|
| T1 | `TIER_LOW` | `ask` | `board-updater`, `test-runner` (boards, summaries, verbose tests) |
| T2 | `TIER_ARCHITECT` | `ask` | `system-architect` (design, DB, RCA, line-range split) |
| T3 | `TIER_CODER` | `ask` | `deep-coder` (refactors, algorithms, concurrency/perf, review) |

### Selection & Fallback Guide (`<20%`/exhausted -> `swarm{action:"model"|"add"}`)
| Tier | Recommended Live Families (check `swarm{action:"models",all:true}`) | Fallback Rule |
|---|---|---|
| `TIER_LOW` | Any `-low` / `-flash` / `flash-lite` (e.g. `gemini-helium-low`, `claude-sonnet-5-5-low`, `gemini-3-flash`) | Prefer separate quota pool from T2/T3 |
| `TIER_ARCHITECT` | Any high/medium reasoning model (e.g. `gemini-helium-high`, `gemini-4-hydrogen-high`, `claude-sonnet-5-5-medium`) | Cross-provider alt if `<20%` |
| `TIER_CODER` | Any top coding model (e.g. `gemini-4-neon-high`, `claude-opus-5-5-high`, `claude-sonnet-5-5-high`) | Cross-provider alt if `<20%` |

## Routing
0. **Resolve Models:** Before first spawn, resolve `TIER_LOW`/`TIER_ARCHITECT`/`TIER_CODER` (from user prompt, pinned table IDs verified against `models`, or ask user from `swarm{action:"models",all:true}`).
1. **Fast-Path Direct (0 spawns):** Zero-edit post, OR <=3 small files (<300L), clear localized fix, fast check (<100L/filterable), no ambiguity/concurrency -> 1 batched pass (read -> edit + `DONE` board -> filtered verify), unless swarm requested.
2. **1-Worker Bundle (1 spawn):** Delegating clear 1-2 code files (no T2->T3) -> 1 worker: `repro->fix->verify->1L board` (`TIER_LOW` 1-strike->`TIER_CODER` simple; `TIER_CODER` complex; `TIER_LOW` board/text). Inline 1L rules in brief (skip `SKILL.md` re-read).
3. **Multi-Step:** Disjoint files (`workspace:"share"` editors; `inherit` rest). `board-updater` async/parallel. Offload >100L/CI suites to `test-runner` (<=15L/fail, `#seq`->`TIER_CODER`). Design/DB/RCA->`TIER_ARCHITECT`; heavy code/perf/review->`TIER_CODER`.
4. **Warm T1:** Reuse 1 T1 via `@mention`; kill/respawn at 5-6 turns & on finish.

## Hygiene, Fail-Fast & Watchdog
- **Context:** Pass `file:start-end`, symbols, criteria, `#seq` (`read_board{seqs:[7]}`) only; no full history/files/logs. `@mention` next actor only.
- **Return:** `@coordinator [done] [OK|FAIL]` + paths + summary/trace, or `[ERROR]` + blocker + target. Zero preamble.
- **1-Strike:** No T1 retry. Warm -> `swarm{action:"model",name,model}` then kill/revert to `TIER_LOW`; cold -> `add` T2/T3.
- **Watchdog:** `status`: `waiting`/stalled w/o `[done]`/`[ERROR]` -> `kill` + 1 Fallback retry (switch to another available same-tier model); else stop & report.
