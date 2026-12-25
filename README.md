# antigravity-swarm-router

**Make Swarm Smarter, Not More Expensive.**

[![CI](https://github.com/Anuphap2/antigravity-swarm-router/actions/workflows/ci.yml/badge.svg)](https://github.com/Anuphap2/antigravity-swarm-router/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/tag/Anuphap2/antigravity-swarm-router?label=version)](https://github.com/Anuphap2/antigravity-swarm-router/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A plug-and-play `AGENTS.md` + `.agent/skills/` router for **Antigravity Swarm Mode** that cuts primary-model quota drain, shrinks test logs by **85–94%**, and reuses warm Tier-1 workers across multi-step builds.

---

## Before vs. After (in 10 Seconds)

```text
BEFORE (Standard Swarm)
  All workers on heavy default model -> board edits + verbose logs drain primary quota
  Every sub-task cold-spawns         -> repeated full-file reads, sequential waits

AFTER (antigravity-swarm-router)
  Ask-First Dynamic Model Picker     -> checks live `models`, lets you pick T1/T2/T3 (never hardcoded)
  Tier 1 (Low / Flash / Claude Low)  -> 0% heavy-coder drain on board updates & test runs
  test-runner compression            -> 1,568–7,310 B raw/verbose logs -> 56–849 B (1 line, -88% to -96%)
  #seq Contract + Line-Range handoff -> parallel Engine+UI builds, 7/141 lines read (-95.0%)
  Warm reuse + async board           -> 1 warm Tier-1 worker reused across rounds (0 cold spawns)
```

---

## Quick Start (3 Steps)

### 1. Install into your project

**macOS / Linux (Bash):**
```bash
curl -fsSL https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.sh | bash
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.ps1 | iex
```

<details>
<summary>Presets, Custom Per-Tier Models, Update, and Uninstall options</summary>

| Preset | Tier 1 (`TIER_LOW`) | Tier 2 (`TIER_ARCHITECT`) | Tier 3 (`TIER_CODER`) | Behavior |
| :--- | :--- | :--- | :--- | :--- |
| `ask` *(default)* | `ask` | `ask` | `ask` | Discovers live `swarm{action:"models",all:true}` and asks you before spawning |
| `helium-neon` | `gemini-helium-low` | `gemini-helium-high` | `gemini-4-neon-high` | Fast Gemini tiered split (verified in live Seat Lock A/B build) |
| `balanced` | `claude-sonnet-5-5-low` | `gemini-4-hydrogen-high` | `gemini-4-neon-high` | Cross-provider Tier 1 quota isolation |
| `speed-first` | `gemini-3-flash` | `gemini-4-hydrogen-high` | `gemini-4-neon-high` | Fastest Tier 1 on Gemini Flash |

```bash
# Bash: install with preset / pin custom models per tier / update / uninstall
curl -fsSL https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.sh | bash -s -- . --preset helium-neon
curl -fsSL https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.sh | bash -s -- . --tier-low gemini-helium-low --tier-arch gemini-helium-high --tier-coder gemini-4-neon-high
curl -fsSL https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.sh | bash -s -- . --update
curl -fsSL https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.sh | bash -s -- . --uninstall
```

```powershell
# PowerShell: install with preset / pin custom models per tier / update / uninstall
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.ps1))) -TargetDir . -Preset helium-neon
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.ps1))) -TargetDir . -TierLow gemini-helium-low -TierArch gemini-helium-high -TierCoder gemini-4-neon-high
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.ps1))) -TargetDir . -Update
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Anuphap2/antigravity-swarm-router/main/install.ps1))) -TargetDir . -Uninstall
```

Both installers preserve unrelated files inside `.agent/`, preserve your installed Tier 1–3 models (including `ask`) during `--update` / `-Update` unless explicitly overridden, and prompt before overwriting or removing `AGENTS.md` (pass `--force` / `-Force` for non-interactive mode).

</details>

### 2. Open a new Antigravity chat
Antigravity discovers `AGENTS.md` and `.agent/skills/*/SKILL.md` on session start.

### 3. Run `/swarm-router`
```text
/swarm-router Fix the race condition in cache.py, run tests, and update BOARD.md
```
By default (`ask`), `/swarm-router` checks `swarm{action: "models", all: true}` and asks which live models you want for each tier before spawning (or mention them inline, or pin them in `AGENTS.md`). You can also target a single tier directly: `/board-updater`, `/test-runner`, `/system-architect`, `/deep-coder`.

---

## Standard Swarm vs. `antigravity-swarm-router`

| Dimension | Standard Swarm | `antigravity-swarm-router` |
| :--- | :--- | :--- |
| **Model Selection** | Coordinator's heavy model on every worker | **Ask-First dynamic picker** (or pinned 3-tier `TIER_LOW`, `TIER_ARCHITECT`, `TIER_CODER`) |
| **Primary Pool Drain** | Board & test runs consume top coding model | Lightweight/isolated Tier 1 -> **0% heavy-coder drain on board/tests** |
| **Test Log Handling** | Coder reads full verbose test logs | `test-runner` strips passing noise -> `file:line` + error only |
| **Cross-Worker Handoffs** | Repeated specs or whole-file reads | `#seq` contracts + `file_path:startLine-endLine` |
| **Worker Lifecycle** | Cold-spawn per task; blocking board waits | **Two-Tier Fast-Path** (0–1 spawn on small fixes), **warm Tier-1 reuse**, **async board** |
| **Stalls & Failures** | May retry/loop or hang silently (`waiting`) | **1-strike Fail-Fast** + **Silent-Stall Watchdog** + **Dynamic Fallback** |

### Measured Benchmarks (Reproducible)

| Metric | Baseline | `antigravity-swarm-router` | Measured Impact |
| :--- | :--- | :--- | :--- |
| **Primary Model on Board & Test Runs** | 100% of tasks | **0%** (offloaded to `TIER_LOW`) | **100% primary pool saved** |
| **Live Full-App A/B (`Seat Lock Demo`, Dec 2026)** | 544s / 6 cold spawns / 100% `neon-high` (6/6) / 1,568 ch test report | **462s / 5 spawns + 3 warm reuses / 25% `neon-high` (2/8) / 56 ch test report** (`helium-low` + `helium-high` + `neon-high`) | **-15.1% time, -66.7% `neon-high` tasks, -96.4% test board report** |
| **Multi-Step Pipeline (7 sub-tasks)** | 171s sequential sum / 7 cold spawns | **109s / 4 spawns** (async + warm reuse) | **36.3% faster, -42.9% spawns** |
| **Line-Range Read Scope (`Neon` on 141-line file)** | 141 lines (100%) | **7 lines** (`pricing_service.py:123-129`) | **-95.0% lines read** |
| **Verbose Test Log (`test-runner`)** | 2,019–3,036 chars raw log | **297 chars** (`[FAIL]`) / **117 chars** (`[OK]`) | **-85.3% to -94.2% log size** |
| **Cross-Worker Handoff Brief** | 1,245 chars (full spec) | **308 chars** (`read_board{seqs:[7]}`) | **-75.3% handoff size** |
| **1–2 File Fix (Single-Worker Threshold)** | 59s / 2 workers (2-stage split) | **34s / 1 worker** (with test pass) | **42.4% faster, -50% workers** |
| **Prompt Footprint (`AGENTS.md` + 5 skills)** | 12,766 chars (~3,191 est tok) | **6,828 chars (~1,707 est tok)** | **-46.5% smaller prompt overhead** |
| **v2 Fast-Path A/B (`setup-bench.py`, `transcript.jsonl`)** | 49.0s / 105,446 non-cache tok / 3 spawns | **15.0s / 38,426 non-cache tok / 1 spawn** | **-69.4% time (3.27× faster), -63.6% tokens** |

### Production Case Study (`seat-lock-demo` — 19 Unit Tests + Live UI)

Full-stack concurrency app (5×5 seat map with 30s TTL locks) built end-to-end via `/swarm-router`:

| Metric | Observed Result |
| :--- | :--- |
| **Worker Spawns vs. Warm Reuses** | **4 spawns / 9 reuses** across **13 dispatches** (`@board-updater` hit 6-turn Context Cap cleanly) |
| **TDD Red Test Log Compression** | **7,310 B (114 lines)** raw log -> **849 B (1 line)** sent to `Neon` (**-88.4% bytes, -99.1% lines**) |
| **Primary Pool Offloaded** | **9 of 13 tasks** (6 board + 3 test runs) executed on Tier 1 (**0%** heavy-coder drain) |
| **Verification & Fault Recovery** | **19/19 unit tests passing**, live browser UI verified; recovered from 2 transient network errors |

> **Reproduce it yourself:** Generate the exact fixture with `python tests/setup-bench.py /tmp/swarm-bench` and follow [tests/repro-benchmark.md](tests/repro-benchmark.md). Verify your own models first via [tests/swarm-smoke-test.md](tests/swarm-smoke-test.md). *(Self-reported benchmarks on Antigravity.)*

---

## Architecture & Model Configuration

```mermaid
flowchart TD
    U[User Request] --> C["/swarm-router (AGENTS.md)"]
    C -->|Step 0: ask or verify live models| M["swarm models -> Pick T1 / T2 / T3"]
    M -->|1-line board post only| BYPASS[Coordinator posts directly]
    M -->|Board edits, async parallel| T1B["Tier 1 Warm: board-updater"]
    M -->|Verbose tests, strip logs| T1T["Tier 1 Warm: test-runner"]
    M -->|Architecture, RCA, #seq contract| T2["Tier 2: system-architect"]
    M -->|1-2 file fix or line-range refactor| T3["Tier 3: deep-coder"]

    T1B -->|Fails once / Ambiguous| T2
    T1T -->|Fails test -> compressed trace| T3
    T1T -->|Env/config blocker| T2
    T2 -->|#seq contract / file:start-end| T3
    T3 -->|Spec gap / Design conflict| T2
    T3 -->|Verify fix| T1T
```

Leave `Model ID` set to `ask` in [AGENTS.md](AGENTS.md) to pick from your live available models every run, or pin specific IDs (see [examples/custom-models.md](examples/custom-models.md)):

| Tier | Variable | Default | Recommended Live Families | Skill Path |
| :--- | :--- | :--- | :--- | :--- |
| Tier 1 (Board) | `TIER_LOW` | `ask` | `gemini-helium-low`, `claude-sonnet-5-5-low`, `gemini-3-flash` | `.agent/skills/board-updater/SKILL.md` |
| Tier 1 (Tests) | `TIER_LOW` | `ask` | `gemini-helium-low`, `claude-sonnet-5-5-low`, `gemini-3-flash` | `.agent/skills/test-runner/SKILL.md` |
| Tier 2 (Architect) | `TIER_ARCHITECT` | `ask` | `gemini-helium-high`, `gemini-4-hydrogen-high`, `claude-sonnet-5-5-medium` | `.agent/skills/system-architect/SKILL.md` |
| Tier 3 (Deep Coder) | `TIER_CODER` | `ask` | `gemini-4-neon-high`, `claude-opus-5-5-high`, `claude-sonnet-5-5-high` | `.agent/skills/deep-coder/SKILL.md` |

---

## Troubleshooting

- **`/swarm-router` does not appear in `/` menu:** Open a **new** Antigravity chat after installing so skills are reloaded, and confirm `.agent/skills/swarm-router/SKILL.md` (or `~/.gemini/config/skills/swarm-router/SKILL.md`) exists.
- **`swarm add` rejects a model ID:** Leave `Model ID` as `ask` in `AGENTS.md` so the router discovers live IDs via `swarm{action: "models", all: true}` and asks you before spawning.
- **A Tier-1 worker goes to `waiting` without posting:** Some models skip `post_message` (observed in `gpt-oss-120b-medium`). The **Stuck-Worker Watchdog** kills it and retries once on another live same-tier model — run [tests/swarm-smoke-test.md](tests/swarm-smoke-test.md) to vet new models first.
- **`install.sh` shows `\r: command not found`:** Pull from `main` or convert CRLF to LF (`sed -i 's/\r$//' install.sh`). `.gitattributes` enforces `eol=lf` for all `.sh` files.

---

## Repository Structure

```text
.
├── .gitattributes
├── .github/
│   ├── ISSUE_TEMPLATE/
│   │   ├── feature-or-preset.md
│   │   └── model-compatibility.md
│   └── workflows/
│       └── ci.yml
├── AGENTS.md
├── CONTRIBUTING.md
├── LICENSE
├── README.md
├── install.sh
├── install.ps1
├── examples/
│   └── custom-models.md
├── tests/
│   ├── repro-benchmark.md
│   ├── setup-bench.py
│   └── swarm-smoke-test.md
└── .agent/
    └── skills/
        ├── swarm-router/SKILL.md
        ├── board-updater/SKILL.md
        ├── test-runner/SKILL.md
        ├── system-architect/SKILL.md
        └── deep-coder/SKILL.md
```

## Contributing & Caveats

- Contributions welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).
- **Prompt-Level Policy:** `AGENTS.md` and `SKILL.md` guide agent behavior; Antigravity does not enforce server-side token hard caps per skill.
- **Keep Skill Count Lean:** Five core skills keep progressive-disclosure context overhead low; avoid adding 10+ niche skills.
- **File Ownership:** Never assign two concurrent workers to edit the same file in `inherit` workspace mode (use `workspace: "share"` or split by file).

## License

MIT — see [LICENSE](LICENSE).
