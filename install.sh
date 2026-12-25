#!/usr/bin/env bash
set -euo pipefail

REPO_ARCHIVE_URL="https://github.com/Anuphap2/antigravity-swarm-router/archive/refs/heads/main.tar.gz"
TARGET_DIR="."
PRESET="ask"
PRESET_SET=0
TIER_LOW_OVERRIDE=""
TIER_ARCH_OVERRIDE=""
TIER_CODER_OVERRIDE=""
MODE="install" # install | update | uninstall
FORCE=0
ROUTER_SKILLS=(swarm-router board-updater test-runner system-architect deep-coder)

usage() {
  cat <<'EOF'
Usage: install.sh [TARGET_DIR] [OPTIONS]

Options:
  --preset <name>       Model preset: ask (default), helium-neon, balanced, speed-first
  --tier-low <model>    Pin Tier 1 (board-updater, test-runner) model ID or 'ask'
  --tier-arch <model>   Pin Tier 2 (system-architect) model ID or 'ask'
  --tier-coder <model>  Pin Tier 3 (deep-coder) model ID or 'ask'
  --update              Update only router SKILL.md files (preserves AGENTS.md & tier models)
  --uninstall           Remove router skills (and prompt before removing AGENTS.md)
  -f, --force           Overwrite or remove AGENTS.md without prompting
  -h, --help            Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --preset)
      [[ $# -ge 2 ]] || { echo "[ERROR] --preset requires a value." >&2; exit 1; }
      PRESET="$2"
      PRESET_SET=1
      shift 2
      ;;
    --preset=*)
      PRESET="${1#*=}"
      PRESET_SET=1
      shift
      ;;
    --tier-low)
      [[ $# -ge 2 ]] || { echo "[ERROR] --tier-low requires a value." >&2; exit 1; }
      TIER_LOW_OVERRIDE="$2"
      shift 2
      ;;
    --tier-low=*)
      TIER_LOW_OVERRIDE="${1#*=}"
      shift
      ;;
    --tier-arch)
      [[ $# -ge 2 ]] || { echo "[ERROR] --tier-arch requires a value." >&2; exit 1; }
      TIER_ARCH_OVERRIDE="$2"
      shift 2
      ;;
    --tier-arch=*)
      TIER_ARCH_OVERRIDE="${1#*=}"
      shift
      ;;
    --tier-coder)
      [[ $# -ge 2 ]] || { echo "[ERROR] --tier-coder requires a value." >&2; exit 1; }
      TIER_CODER_OVERRIDE="$2"
      shift 2
      ;;
    --tier-coder=*)
      TIER_CODER_OVERRIDE="${1#*=}"
      shift
      ;;
    --update)
      MODE="update"
      shift
      ;;
    --uninstall)
      MODE="uninstall"
      shift
      ;;
    -f|--force)
      FORCE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "[ERROR] Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
    *)
      TARGET_DIR="$1"
      shift
      ;;
  esac
done

case "$PRESET" in
  ask)
    TIER_LOW_MODEL="ask"
    TIER_ARCH_MODEL="ask"
    TIER_CODER_MODEL="ask"
    ;;
  helium-neon)
    TIER_LOW_MODEL="gemini-helium-low"
    TIER_ARCH_MODEL="gemini-helium-high"
    TIER_CODER_MODEL="gemini-4-neon-high"
    ;;
  balanced)
    TIER_LOW_MODEL="claude-sonnet-5-5-low"
    TIER_ARCH_MODEL="gemini-4-hydrogen-high"
    TIER_CODER_MODEL="gemini-4-neon-high"
    ;;
  speed-first)
    TIER_LOW_MODEL="gemini-3-flash"
    TIER_ARCH_MODEL="gemini-4-hydrogen-high"
    TIER_CODER_MODEL="gemini-4-neon-high"
    ;;
  quota-saver)
    echo "[WARN] Preset 'quota-saver' (legacy argon) is deprecated; using 'ask' dynamic selection instead." >&2
    PRESET="ask"
    TIER_LOW_MODEL="ask"
    TIER_ARCH_MODEL="ask"
    TIER_CODER_MODEL="ask"
    ;;
  *)
    echo "[ERROR] Invalid preset '$PRESET'. Use: ask | helium-neon | balanced | speed-first" >&2
    exit 1
    ;;
esac

confirm_prompt() {
  local prompt_msg="$1"
  local reply="n"
  if { exec 3< /dev/tty; } 2>/dev/null; then
    read -r -u 3 -p "$prompt_msg " reply || reply="n"
    exec 3<&-
  elif [[ -t 0 ]]; then
    read -r -p "$prompt_msg " reply || reply="n"
  else
    return 2
  fi
  [[ "$reply" =~ ^[Yy]$ ]]
}

replace_in_file() {
  local file="$1"
  local old="$2"
  local new="$3"
  [[ -f "$file" ]] || return 0
  local escaped_old escaped_new
  escaped_old="$(printf '%s\n' "$old" | sed 's/[.[\*^$()+?{}|\\]/\\&/g')"
  escaped_new="$(printf '%s\n' "$new" | sed 's/[\&|]/\\&/g')"
  sed "s|$escaped_old|$escaped_new|g" "$file" > "$file.tmp" && mv "$file.tmp" "$file"
}

detect_installed_tier_model() {
  local target_dir="$1"
  local tier_var="$2"
  shift 2
  local fallback_skills=("$@")
  local line=""
  local agents_re="^\\|[[:space:]]*[^|]+\\|[[:space:]]*\`${tier_var}\`[[:space:]]*\\|[[:space:]]*\`([^\`[:space:]]+)\`[[:space:]]*\\|[^|]*\\|"
  local model_re='^model:[[:space:]]*([^[:space:]]+)'

  if [[ -f "$target_dir/AGENTS.md" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"
      if [[ "$line" =~ $agents_re ]]; then
        printf '%s\n' "${BASH_REMATCH[1]}"
        return 0
      fi
    done < "$target_dir/AGENTS.md"
  fi

  local skill skill_md
  for skill in "${fallback_skills[@]}"; do
    skill_md="$target_dir/.agent/skills/$skill/SKILL.md"
    if [[ -f "$skill_md" ]]; then
      while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        if [[ "$line" =~ $model_re ]]; then
          printf '%s\n' "${BASH_REMATCH[1]}"
          return 0
        fi
      done < "$skill_md"
    fi
  done

  return 1
}

if [[ "$MODE" == "uninstall" ]]; then
  if [[ ! -d "$TARGET_DIR" ]]; then
    echo "[ERROR] Target directory does not exist: $TARGET_DIR" >&2
    exit 1
  fi
  TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"

  for skill in "${ROUTER_SKILLS[@]}"; do
    skill_dir="$TARGET_DIR/.agent/skills/$skill"
    if [[ -d "$skill_dir" ]]; then
      rm -rf "$skill_dir"
      echo "[OK] Removed $skill_dir"
    fi
  done
  rmdir "$TARGET_DIR/.agent/skills" 2>/dev/null || true
  rmdir "$TARGET_DIR/.agent" 2>/dev/null || true

  if [[ -f "$TARGET_DIR/AGENTS.md" ]]; then
    if [[ "$FORCE" -eq 1 ]]; then
      rm -f "$TARGET_DIR/AGENTS.md"
      echo "[OK] Removed $TARGET_DIR/AGENTS.md"
    else
      rc=0
      confirm_prompt "[WARN] Remove $TARGET_DIR/AGENTS.md? [y/N]" || rc=$?
      if [[ "$rc" -eq 0 ]]; then
        rm -f "$TARGET_DIR/AGENTS.md"
        echo "[OK] Removed $TARGET_DIR/AGENTS.md"
      elif [[ "$rc" -eq 2 ]]; then
        echo "[SKIP] Kept $TARGET_DIR/AGENTS.md (non-interactive; pass --force to remove)."
      else
        echo "[SKIP] Kept $TARGET_DIR/AGENTS.md"
      fi
    fi
  fi
  echo "[DONE] Uninstalled antigravity-swarm-router from $TARGET_DIR"
  exit 0
fi

mkdir -p "$TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"

SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

TMP_DIR=""
cleanup() {
  if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/AGENTS.md" && -d "$SCRIPT_DIR/.agent/skills" ]]; then
  SOURCE_DIR="$SCRIPT_DIR"
else
  TMP_DIR="$(mktemp -d)"
  echo "[INFO] Fetching antigravity-swarm-router..."
  curl -fsSL "$REPO_ARCHIVE_URL" | tar -xz -C "$TMP_DIR"
  SOURCE_DIR="$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  if [[ -z "$SOURCE_DIR" || ! -f "$SOURCE_DIR/AGENTS.md" ]]; then
    echo "[ERROR] Failed to locate AGENTS.md in downloaded archive." >&2
    exit 1
  fi
fi

INSTALLED_AGENTS=0
PRESET_LABEL="$PRESET"
if [[ "$MODE" == "update" ]]; then
  echo "[INFO] Update mode: preserving existing AGENTS.md"
  if [[ "$PRESET_SET" -eq 0 ]]; then
    DETECTED_LOW="$(detect_installed_tier_model "$TARGET_DIR" "TIER_LOW" board-updater test-runner || true)"
    DETECTED_ARCH="$(detect_installed_tier_model "$TARGET_DIR" "TIER_ARCHITECT" system-architect || true)"
    DETECTED_CODER="$(detect_installed_tier_model "$TARGET_DIR" "TIER_CODER" deep-coder || true)"
    [[ -n "$DETECTED_LOW" ]] && TIER_LOW_MODEL="$DETECTED_LOW"
    [[ -n "$DETECTED_ARCH" ]] && TIER_ARCH_MODEL="$DETECTED_ARCH"
    [[ -n "$DETECTED_CODER" ]] && TIER_CODER_MODEL="$DETECTED_CODER"
    PRESET_LABEL="preserved (T1=$TIER_LOW_MODEL, T2=$TIER_ARCH_MODEL, T3=$TIER_CODER_MODEL)"
    echo "[INFO] Preserving models: T1=$TIER_LOW_MODEL, T2=$TIER_ARCH_MODEL, T3=$TIER_CODER_MODEL"
  fi
elif [[ -f "$TARGET_DIR/AGENTS.md" && "$FORCE" -ne 1 ]]; then
  rc=0
  confirm_prompt "[WARN] $TARGET_DIR/AGENTS.md already exists. Overwrite? [y/N]" || rc=$?
  if [[ "$rc" -eq 0 ]]; then
    cp "$SOURCE_DIR/AGENTS.md" "$TARGET_DIR/AGENTS.md"
    INSTALLED_AGENTS=1
    echo "[OK] Overwrote $TARGET_DIR/AGENTS.md"
  elif [[ "$rc" -eq 2 ]]; then
    echo "[SKIP] $TARGET_DIR/AGENTS.md exists (non-interactive; pass --force to overwrite)."
    echo "[SKIP] Kept existing $TARGET_DIR/AGENTS.md"
  else
    echo "[SKIP] Kept existing $TARGET_DIR/AGENTS.md"
  fi
else
  cp "$SOURCE_DIR/AGENTS.md" "$TARGET_DIR/AGENTS.md"
  INSTALLED_AGENTS=1
  echo "[OK] Installed $TARGET_DIR/AGENTS.md"
fi

if [[ -n "$TIER_LOW_OVERRIDE" ]]; then TIER_LOW_MODEL="$TIER_LOW_OVERRIDE"; fi
if [[ -n "$TIER_ARCH_OVERRIDE" ]]; then TIER_ARCH_MODEL="$TIER_ARCH_OVERRIDE"; fi
if [[ -n "$TIER_CODER_OVERRIDE" ]]; then TIER_CODER_MODEL="$TIER_CODER_OVERRIDE"; fi
if [[ -n "$TIER_LOW_OVERRIDE" || -n "$TIER_ARCH_OVERRIDE" || -n "$TIER_CODER_OVERRIDE" ]]; then
  PRESET_LABEL="custom (T1=$TIER_LOW_MODEL, T2=$TIER_ARCH_MODEL, T3=$TIER_CODER_MODEL)"
fi

if [[ "$INSTALLED_AGENTS" -eq 1 ]]; then
  if [[ "$TIER_LOW_MODEL" != "ask" ]]; then
    replace_in_file "$TARGET_DIR/AGENTS.md" '| T1 | `TIER_LOW` | `ask` |' "| T1 | \`TIER_LOW\` | \`$TIER_LOW_MODEL\` |"
  fi
  if [[ "$TIER_ARCH_MODEL" != "ask" ]]; then
    replace_in_file "$TARGET_DIR/AGENTS.md" '| T2 | `TIER_ARCHITECT` | `ask` |' "| T2 | \`TIER_ARCHITECT\` | \`$TIER_ARCH_MODEL\` |"
  fi
  if [[ "$TIER_CODER_MODEL" != "ask" ]]; then
    replace_in_file "$TARGET_DIR/AGENTS.md" '| T3 | `TIER_CODER` | `ask` |' "| T3 | \`TIER_CODER\` | \`$TIER_CODER_MODEL\` |"
  fi
  echo "[OK] Configured models in AGENTS.md (T1=$TIER_LOW_MODEL, T2=$TIER_ARCH_MODEL, T3=$TIER_CODER_MODEL)"
fi

mkdir -p "$TARGET_DIR/.agent/skills"
for skill in "${ROUTER_SKILLS[@]}"; do
  if [[ -d "$SOURCE_DIR/.agent/skills/$skill" ]]; then
    mkdir -p "$TARGET_DIR/.agent/skills/$skill"
    cp -R "$SOURCE_DIR/.agent/skills/$skill/." "$TARGET_DIR/.agent/skills/$skill/"
    skill_md="$TARGET_DIR/.agent/skills/$skill/SKILL.md"
    case "$skill" in
      swarm-router)
        [[ "$TIER_LOW_MODEL" != "ask" ]] && replace_in_file "$skill_md" '`TIER_LOW` = `ask`' "\`TIER_LOW\` = \`$TIER_LOW_MODEL\`"
        [[ "$TIER_ARCH_MODEL" != "ask" ]] && replace_in_file "$skill_md" '`TIER_ARCHITECT` = `ask`' "\`TIER_ARCHITECT\` = \`$TIER_ARCH_MODEL\`"
        [[ "$TIER_CODER_MODEL" != "ask" ]] && replace_in_file "$skill_md" '`TIER_CODER` = `ask`' "\`TIER_CODER\` = \`$TIER_CODER_MODEL\`"
        ;;
      board-updater|test-runner)
        [[ "$TIER_LOW_MODEL" != "ask" ]] && replace_in_file "$skill_md" 'model: ask' "model: $TIER_LOW_MODEL"
        ;;
      system-architect)
        [[ "$TIER_ARCH_MODEL" != "ask" ]] && replace_in_file "$skill_md" 'model: ask' "model: $TIER_ARCH_MODEL"
        ;;
      deep-coder)
        [[ "$TIER_CODER_MODEL" != "ask" ]] && replace_in_file "$skill_md" 'model: ask' "model: $TIER_CODER_MODEL"
        ;;
    esac
    echo "[OK] Installed $TARGET_DIR/.agent/skills/$skill"
  fi
done

echo "[DONE] antigravity-swarm-router ($MODE, preset=$PRESET_LABEL) applied to $TARGET_DIR"
