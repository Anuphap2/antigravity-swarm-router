param(
    [string]$TargetDir = ".",
    [ValidateSet("ask", "helium-neon", "balanced", "speed-first", "quota-saver")]
    [string]$Preset = "ask",
    [string]$TierLow = "",
    [string]$TierArch = "",
    [string]$TierCoder = "",
    [switch]$Update,
    [switch]$Uninstall,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

$RepoZipUrl = "https://github.com/Anuphap2/antigravity-swarm-router/archive/refs/heads/main.zip"
$RouterSkills = @("swarm-router", "board-updater", "test-runner", "system-architect", "deep-coder")

if ($Preset -eq "quota-saver") {
    Write-Warning "Preset 'quota-saver' (legacy argon) is deprecated; using 'ask' dynamic selection instead."
    $Preset = "ask"
}

$PresetMap = @{
    "ask"         = @{ Low = "ask";                   Arch = "ask";                    Coder = "ask" }
    "helium-neon" = @{ Low = "gemini-helium-low";     Arch = "gemini-helium-high";     Coder = "gemini-4-neon-high" }
    "balanced"    = @{ Low = "claude-sonnet-5-5-low"; Arch = "gemini-4-hydrogen-high"; Coder = "gemini-4-neon-high" }
    "speed-first" = @{ Low = "gemini-3-flash";        Arch = "gemini-4-hydrogen-high"; Coder = "gemini-4-neon-high" }
}

$TierLowModel = $PresetMap[$Preset].Low
$TierArchModel = $PresetMap[$Preset].Arch
$TierCoderModel = $PresetMap[$Preset].Coder
$PresetExplicit = $PSBoundParameters.ContainsKey("Preset")

function Get-InstalledTierModel {
    param(
        [string]$TargetRoot,
        [string]$TierVar,
        [string[]]$FallbackSkills
    )

    $AgentsPath = Join-Path $TargetRoot "AGENTS.md"
    if (Test-Path -LiteralPath $AgentsPath) {
        $Pattern = '^\|\s*[^|]+\|\s*`' + [regex]::Escape($TierVar) + '`\s*\|\s*`([^`\s]+)`\s*\|[^|]*\|'
        foreach ($Line in [System.IO.File]::ReadAllLines($AgentsPath)) {
            if ($Line -match $Pattern) {
                return $Matches[1]
            }
        }
    }

    foreach ($Skill in $FallbackSkills) {
        $SkillMd = Join-Path $TargetRoot ".agent\skills\$Skill\SKILL.md"
        if (Test-Path -LiteralPath $SkillMd) {
            foreach ($Line in [System.IO.File]::ReadAllLines($SkillMd)) {
                if ($Line -match '^model:\s*(\S+)') {
                    return $Matches[1]
                }
            }
        }
    }

    return $null
}

if ($Uninstall) {
    if (-not (Test-Path -LiteralPath $TargetDir)) {
        throw "Target directory does not exist: $TargetDir"
    }
    $ResolvedTarget = (Resolve-Path -LiteralPath $TargetDir).Path

    foreach ($Skill in $RouterSkills) {
        $SkillDir = Join-Path $ResolvedTarget ".agent\skills\$Skill"
        if (Test-Path -LiteralPath $SkillDir) {
            Remove-Item -LiteralPath $SkillDir -Recurse -Force
            Write-Host "[OK] Removed $SkillDir"
        }
    }

    $SkillsRoot = Join-Path $ResolvedTarget ".agent\skills"
    $AgentRoot = Join-Path $ResolvedTarget ".agent"
    if ((Test-Path -LiteralPath $SkillsRoot) -and ((Get-ChildItem -LiteralPath $SkillsRoot -Force | Measure-Object).Count -eq 0)) {
        Remove-Item -LiteralPath $SkillsRoot -Force
    }
    if ((Test-Path -LiteralPath $AgentRoot) -and ((Get-ChildItem -LiteralPath $AgentRoot -Force | Measure-Object).Count -eq 0)) {
        Remove-Item -LiteralPath $AgentRoot -Force
    }

    $TargetAgents = Join-Path $ResolvedTarget "AGENTS.md"
    if (Test-Path -LiteralPath $TargetAgents) {
        if ($Force) {
            Remove-Item -LiteralPath $TargetAgents -Force
            Write-Host "[OK] Removed $TargetAgents"
        } else {
            $Answer = Read-Host "[WARN] Remove $TargetAgents? [y/N]"
            if ($Answer -match "^[Yy]$") {
                Remove-Item -LiteralPath $TargetAgents -Force
                Write-Host "[OK] Removed $TargetAgents"
            } else {
                Write-Host "[SKIP] Kept $TargetAgents"
            }
        }
    }

    Write-Host "[DONE] Uninstalled antigravity-swarm-router from $ResolvedTarget"
    exit 0
}

if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}
$ResolvedTarget = (Resolve-Path -LiteralPath $TargetDir).Path

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { "" }
$TempDir = $null
$SourceDir = $null

try {
    if ($ScriptDir -and (Test-Path (Join-Path $ScriptDir "AGENTS.md")) -and (Test-Path (Join-Path $ScriptDir ".agent\skills"))) {
        $SourceDir = $ScriptDir
    } else {
        $TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("agy-swarm-router-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $TempDir -Force | Out-Null
        $ZipPath = Join-Path $TempDir "repo.zip"

        Write-Host "[INFO] Fetching antigravity-swarm-router..."
        Invoke-WebRequest -Uri $RepoZipUrl -OutFile $ZipPath -UseBasicParsing
        Expand-Archive -Path $ZipPath -DestinationPath $TempDir -Force

        $Extracted = Get-ChildItem -Path $TempDir -Directory | Select-Object -First 1
        if (-not $Extracted -or -not (Test-Path (Join-Path $Extracted.FullName "AGENTS.md"))) {
            throw "Failed to locate AGENTS.md in downloaded archive."
        }
        $SourceDir = $Extracted.FullName
    }

    $TargetAgents = Join-Path $ResolvedTarget "AGENTS.md"
    $SourceAgents = Join-Path $SourceDir "AGENTS.md"
    $InstalledAgents = $false
    $PresetLabel = $Preset

    if ($Update) {
        Write-Host "[INFO] Update mode: preserving existing AGENTS.md"
        if (-not $PresetExplicit) {
            $DetectedLow = Get-InstalledTierModel -TargetRoot $ResolvedTarget -TierVar "TIER_LOW" -FallbackSkills @("board-updater", "test-runner")
            $DetectedArch = Get-InstalledTierModel -TargetRoot $ResolvedTarget -TierVar "TIER_ARCHITECT" -FallbackSkills @("system-architect")
            $DetectedCoder = Get-InstalledTierModel -TargetRoot $ResolvedTarget -TierVar "TIER_CODER" -FallbackSkills @("deep-coder")
            if ($DetectedLow) { $TierLowModel = $DetectedLow }
            if ($DetectedArch) { $TierArchModel = $DetectedArch }
            if ($DetectedCoder) { $TierCoderModel = $DetectedCoder }
            $PresetLabel = "preserved (T1=$TierLowModel, T2=$TierArchModel, T3=$TierCoderModel)"
            Write-Host "[INFO] Preserving models: T1=$TierLowModel, T2=$TierArchModel, T3=$TierCoderModel"
        }
    } elseif ((Test-Path -LiteralPath $TargetAgents) -and -not $Force) {
        $Answer = Read-Host "[WARN] $TargetAgents already exists. Overwrite? [y/N]"
        if ($Answer -match "^[Yy]$") {
            Copy-Item -LiteralPath $SourceAgents -Destination $TargetAgents -Force
            $InstalledAgents = $true
            Write-Host "[OK] Overwrote $TargetAgents"
        } else {
            Write-Host "[SKIP] Kept existing $TargetAgents"
        }
    } else {
        Copy-Item -LiteralPath $SourceAgents -Destination $TargetAgents -Force
        $InstalledAgents = $true
        Write-Host "[OK] Installed $TargetAgents"
    }

    if ($TierLow) { $TierLowModel = $TierLow }
    if ($TierArch) { $TierArchModel = $TierArch }
    if ($TierCoder) { $TierCoderModel = $TierCoder }
    if ($TierLow -or $TierArch -or $TierCoder) {
        $PresetLabel = "custom (T1=$TierLowModel, T2=$TierArchModel, T3=$TierCoderModel)"
    }

    if ($InstalledAgents) {
        $Content = [System.IO.File]::ReadAllText($TargetAgents)
        if ($TierLowModel -ne "ask") {
            $Content = $Content.Replace('| T1 | `TIER_LOW` | `ask` |', "| T1 | ``TIER_LOW`` | ``$TierLowModel`` |")
        }
        if ($TierArchModel -ne "ask") {
            $Content = $Content.Replace('| T2 | `TIER_ARCHITECT` | `ask` |', "| T2 | ``TIER_ARCHITECT`` | ``$TierArchModel`` |")
        }
        if ($TierCoderModel -ne "ask") {
            $Content = $Content.Replace('| T3 | `TIER_CODER` | `ask` |', "| T3 | ``TIER_CODER`` | ``$TierCoderModel`` |")
        }
        [System.IO.File]::WriteAllText($TargetAgents, $Content, [System.Text.UTF8Encoding]::new($false))
        Write-Host "[OK] Configured models in AGENTS.md (T1=$TierLowModel, T2=$TierArchModel, T3=$TierCoderModel)"
    }

    $TargetSkillsRoot = Join-Path $ResolvedTarget ".agent\skills"
    New-Item -ItemType Directory -Path $TargetSkillsRoot -Force | Out-Null

    foreach ($Skill in $RouterSkills) {
        $SrcSkill = Join-Path $SourceDir ".agent\skills\$Skill"
        $DstSkill = Join-Path $TargetSkillsRoot $Skill
        if (Test-Path -LiteralPath $SrcSkill) {
            if (-not (Test-Path -LiteralPath $DstSkill)) {
                New-Item -ItemType Directory -Path $DstSkill -Force | Out-Null
            }
            Copy-Item -Path (Join-Path $SrcSkill "*") -Destination $DstSkill -Recurse -Force
            $SkillMd = Join-Path $DstSkill "SKILL.md"
            $SkillText = [System.IO.File]::ReadAllText($SkillMd)
            $Updated = $false

            if ($Skill -eq "swarm-router") {
                if ($TierLowModel -ne "ask") {
                    $SkillText = $SkillText.Replace('`TIER_LOW` = `ask`', "``TIER_LOW`` = ``$TierLowModel``")
                    $Updated = $true
                }
                if ($TierArchModel -ne "ask") {
                    $SkillText = $SkillText.Replace('`TIER_ARCHITECT` = `ask`', "``TIER_ARCHITECT`` = ``$TierArchModel``")
                    $Updated = $true
                }
                if ($TierCoderModel -ne "ask") {
                    $SkillText = $SkillText.Replace('`TIER_CODER` = `ask`', "``TIER_CODER`` = ``$TierCoderModel``")
                    $Updated = $true
                }
            } elseif (($Skill -in @("board-updater", "test-runner")) -and ($TierLowModel -ne "ask")) {
                $SkillText = $SkillText.Replace("model: ask", "model: $TierLowModel")
                $Updated = $true
            } elseif (($Skill -eq "system-architect") -and ($TierArchModel -ne "ask")) {
                $SkillText = $SkillText.Replace("model: ask", "model: $TierArchModel")
                $Updated = $true
            } elseif (($Skill -eq "deep-coder") -and ($TierCoderModel -ne "ask")) {
                $SkillText = $SkillText.Replace("model: ask", "model: $TierCoderModel")
                $Updated = $true
            }

            if ($Updated) {
                [System.IO.File]::WriteAllText($SkillMd, $SkillText, [System.Text.UTF8Encoding]::new($false))
            }
            Write-Host "[OK] Installed $DstSkill"
        }
    }

    $ModeLabel = if ($Update) { "update" } else { "install" }
    Write-Host "[DONE] antigravity-swarm-router ($ModeLabel, preset=$PresetLabel) applied to $ResolvedTarget"
}
finally {
    if ($TempDir -and (Test-Path -LiteralPath $TempDir)) {
        Remove-Item -LiteralPath $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
