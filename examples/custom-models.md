# Customizing Model Mappings

By default (`ask`), `antigravity-swarm-router` **never hardcodes unavailable models**. Before spawning workers, it runs `swarm{action: "models", all: true}` and **asks you** which live models to use for `TIER_LOW`, `TIER_ARCHITECT`, and `TIER_CODER`.

If you prefer to pin models so the router skips asking, either edit the top table in `AGENTS.md` or install with a preset / custom per-tier flags:

## 1. Built-In Install Presets

```bash
# Bash (default is --preset ask)
bash install.sh . --preset helium-neon
bash install.sh . --preset balanced
bash install.sh . --preset speed-first

# Or pin any exact model IDs per tier:
bash install.sh . --tier-low gemini-helium-low --tier-arch gemini-helium-high --tier-coder gemini-4-neon-high
```

```powershell
# PowerShell (default is -Preset ask)
.\install.ps1 -TargetDir . -Preset helium-neon
.\install.ps1 -TargetDir . -TierLow gemini-helium-low -TierArch gemini-helium-high -TierCoder gemini-4-neon-high
```

| Tier | Variable | `ask` *(default)* | `helium-neon` | `balanced` | `speed-first` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Tier 1 (`board-updater` & `test-runner`) | `TIER_LOW` | `ask` (live picker) | `gemini-helium-low` | `claude-sonnet-5-5-low` | `gemini-3-flash` |
| Tier 2 (`system-architect`) | `TIER_ARCHITECT` | `ask` (live picker) | `gemini-helium-high` | `gemini-4-hydrogen-high` | `gemini-4-hydrogen-high` |
| Tier 3 (`deep-coder`) | `TIER_CODER` | `ask` (live picker) | `gemini-4-neon-high` | `gemini-4-neon-high` | `gemini-4-neon-high` |

## 2. Check Available Models & Live Quotas

```text
swarm{action: "models", all: true}
```

Inspect the returned `models` list (and `quotas` if available). Pick a Tier 1 model in a **lightweight or separate quota bucket** from Tier 2/3 so routine board updates and verbose test runs do not drain your heavy-coding model.

## 3. Example: Cross-Provider Pinned Mapping (`AGENTS.md`)

```markdown
| Tier | Var | Model ID | Skills / Scope |
|---|---|---|---|
| T1 | `TIER_LOW` | `claude-sonnet-5-5-low` | `board-updater`, `test-runner` (boards, summaries, verbose tests) |
| T2 | `TIER_ARCHITECT` | `claude-sonnet-5-5-medium` | `system-architect` (design, DB, RCA, line-range split) |
| T3 | `TIER_CODER` | `claude-opus-5-5-high` | `deep-coder` (refactors, algorithms, concurrency/perf, review) |
```

## 4. Sync Skill Frontmatter (Optional)

If your runtime reads `model:` directly from each `SKILL.md`, mirror the change (or leave `model: ask` for dynamic selection) in:

- `.agent/skills/board-updater/SKILL.md`
- `.agent/skills/test-runner/SKILL.md`
- `.agent/skills/system-architect/SKILL.md`
- `.agent/skills/deep-coder/SKILL.md`

Then run the checks in [tests/swarm-smoke-test.md](../tests/swarm-smoke-test.md) to verify `edit + post_message` compliance before using new models in production swarms.
