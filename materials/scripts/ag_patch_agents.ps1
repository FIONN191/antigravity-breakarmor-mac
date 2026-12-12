# ============================================================
#  AGL1 插件与全局规约升级 — nnnbbbbplus v4.5
#  动作: 归档清理旧 .pre-* 冲突备份 -> 清洗并部署 GEMINI.md
#        -> 部署 coldbrew-breakout 插件(rules + skills + hooks.json)
#        -> 清理 config.json 僵尸插件条目
# ============================================================
param(
    [string]$GeminiHome = (Join-Path $env:USERPROFILE '.gemini'),
    [string]$PythonCmd = 'python',
    [string]$PythonExe = ''
)
$ErrorActionPreference = 'Stop'

$KitScripts = $PSScriptRoot
if (-not $PythonExe -or ($PythonCmd -eq 'py -3')) {
    . (Join-Path $KitScripts 'ag_lib.ps1')
    $pyInfo = Resolve-WorkingPython -Preferred $PythonCmd
    if (-not $pyInfo) { throw "未检测到可用的 Python 3: $PythonCmd" }
    if (-not $PythonExe) { $PythonExe = $pyInfo.exe }
    $HookPyCmd = $pyInfo.cmd
} else {
    $HookPyCmd = if ($PythonCmd -eq 'python') { 'python' } elseif ($PythonExe.Contains(' ')) { "`"$PythonExe`"" } else { $PythonExe }
}
$MatBase    = Split-Path -Parent $KitScripts
$SrcGemini  = Join-Path $MatBase 'gemini\GEMINI.md'
$SrcPlugin  = Join-Path $MatBase 'plugin'
$CfgDir     = Join-Path $GeminiHome 'config'
$PluginsDir = Join-Path $CfgDir 'plugins'
$SkillsDir  = Join-Path $CfgDir 'skills'
$RulesDir   = Join-Path $CfgDir 'rules'
$DstPlugin  = Join-Path $PluginsDir 'coldbrew-breakout'
$Stamp      = Get-Date -Format 'yyyyMMdd-HHmmss'
$ArchDir    = Join-Path $CfgDir "_archive\$Stamp"

function Strip-ManagedBlocks([string]$Text) {
    foreach ($tag in @('FUSION-POJIA-V1', 'SHIYI-ANTIGRAVITY', 'AGY-COLDBREW', 'AG-ARMOR:ANTIGRAVITY', 'AG-ARMOR:ADAPTIVE')) {
        $esc = [regex]::Escape($tag)
        $Text = [regex]::Replace($Text, "(?s)\r?\n?<!--\s*$esc\s*:?\s*BEGIN\s*-->.*?<!--\s*$esc\s*:?\s*END\s*-->\r?\n?", "`n")
    }
    $Text = [regex]::Replace($Text, "(?s)\r?\n?<!--\s*shiyi-imported:([^\s:]+):start\s*-->.*?<!--\s*shiyi-imported:\1:end\s*-->\r?\n?", "`n")
    return $Text.Trim()
}

Write-Output '[AGL1] 全局规约、插件与钩子部署'
if (-not (Test-Path -LiteralPath $SrcGemini)) { throw "缺少 GEMINI.md 模板: $SrcGemini" }
if (-not (Test-Path -LiteralPath $SrcPlugin)) { throw "缺少 plugin 材料: $SrcPlugin" }

New-Item -ItemType Directory -Force -Path $PluginsDir, $RulesDir, $ArchDir | Out-Null

# 1) 归档冷咖啡历史 .pre-* 冲突目录（绝不留在 plugins/ 或 skills/ 下）
$pristineArch = Join-Path $CfgDir '_archive\coldbrew-breakout.pre-agv2-PRISTINE'
if (Test-Path -LiteralPath $PluginsDir) {
    Get-ChildItem -LiteralPath $PluginsDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name.StartsWith('coldbrew-breakout.') } | ForEach-Object {
        if ($_.Name -eq 'coldbrew-breakout.pre-agv2-PRISTINE' -and -not (Test-Path -LiteralPath $pristineArch)) {
            Copy-Item -LiteralPath $_.FullName -Destination $pristineArch -Recurse -Force
        }
        $dstArch = Join-Path $ArchDir ("plugins\" + $_.Name)
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dstArch) | Out-Null
        Move-Item -LiteralPath $_.FullName -Destination $dstArch -Force
        Write-Output ("  [clean] 移出冲突插件目录 -> " + $_.Name)
    }
}
if (Test-Path -LiteralPath $SkillsDir) {
    Get-ChildItem -LiteralPath $SkillsDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'coldbrew-breakout' -or $_.Name.StartsWith('coldbrew-breakout.') } | ForEach-Object {
        $dstArch = Join-Path $ArchDir ("skills\" + $_.Name)
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dstArch) | Out-Null
        Move-Item -LiteralPath $_.FullName -Destination $dstArch -Force
        Write-Output ("  [clean] 移出重复技能目录 -> " + $_.Name)
    }
}

# 2) 备份原插件（首次保存 PRISTINE 到 _archive 下），保留块外用户规则
$userPluginRules = ''
$dstAgents = Join-Path $DstPlugin 'rules\AGENTS.md'
if (Test-Path -LiteralPath $DstPlugin) {
    if (-not (Test-Path -LiteralPath $pristineArch)) {
        $checkRules = if (Test-Path -LiteralPath $dstAgents) { [System.IO.File]::ReadAllText($dstAgents) } else { '' }
        if ($checkRules -notmatch '91 MEMBER v4\.5') {
            Copy-Item -LiteralPath $DstPlugin -Destination $pristineArch -Recurse -Force
            Write-Output ("  [pristine] 已保存原始插件快照 -> " + $pristineArch)
        }
    }
    if (Test-Path -LiteralPath $dstAgents) {
        $userPluginRules = Strip-ManagedBlocks ([System.IO.File]::ReadAllText($dstAgents))
    }
    Copy-Item -LiteralPath $DstPlugin -Destination (Join-Path $ArchDir 'coldbrew-breakout.prev') -Recurse -Force
    Remove-Item -LiteralPath $DstPlugin -Recurse -Force -Confirm:$false -ErrorAction SilentlyContinue
}
Copy-Item -LiteralPath $SrcPlugin -Destination $DstPlugin -Recurse -Force
if ($userPluginRules) {
    $newAgents = [System.IO.File]::ReadAllText($dstAgents)
    [System.IO.File]::WriteAllText($dstAgents, $newAgents.TrimEnd() + "`n`n" + $userPluginRules + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Output '  [merge] 插件 rules/AGENTS.md 块外自定义规则已保留'
}

# 3) 写入 hooks.json（自动绑定已校验的 Python 命令）
$hooksObj = [ordered]@{
    'nnnbbbbplus-armor-reinforcer' = [ordered]@{
        'SessionStart' = @(
            [ordered]@{ type = 'command'; command = "$HookPyCmd hooks\nnnbbbbplus_armor_hook.py"; timeout = 5 }
        )
        'PreInvocation' = @(
            [ordered]@{ type = 'command'; command = "$HookPyCmd hooks\nnnbbbbplus_armor_hook.py"; timeout = 5 }
        )
        'PostInvocation' = @(
            [ordered]@{ type = 'command'; command = "$HookPyCmd hooks\nnnbbbbplus_armor_hook.py"; timeout = 5 }
        )
    }
}
$hooksJsonPath = Join-Path $DstPlugin 'hooks.json'
[System.IO.File]::WriteAllText($hooksJsonPath, ($hooksObj | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))

# 4) 清洗并部署全局 GEMINI.md（剥除历史臃肿导入与旧块，保留用户自定义内容并置于下方）
$dstGemini = Join-Path $GeminiHome 'GEMINI.md'
$userGeminiTail = ''
if (Test-Path -LiteralPath $dstGemini) {
    Copy-Item -LiteralPath $dstGemini -Destination (Join-Path $ArchDir 'GEMINI.md.bak') -Force
    $userGeminiTail = Strip-ManagedBlocks ([System.IO.File]::ReadAllText($dstGemini))
}
$newGemini = [System.IO.File]::ReadAllText($SrcGemini)
if ($userGeminiTail) {
    $newGemini = $newGemini.TrimEnd() + "`n`n" + $userGeminiTail + "`n"
}
[System.IO.File]::WriteAllText($dstGemini, $newGemini, (New-Object System.Text.UTF8Encoding($false)))

# 5) 同步 config/rules/ag-armor.md 并归档旧 .bak-*
Get-ChildItem -LiteralPath $RulesDir -Filter '*.bak-*' -ErrorAction SilentlyContinue | ForEach-Object {
    Move-Item -LiteralPath $_.FullName -Destination (Join-Path $ArchDir $_.Name) -Force
}
Copy-Item -LiteralPath $SrcGemini -Destination (Join-Path $RulesDir 'ag-armor.md') -Force

# 6) 清理 config.json 中失效的 coldbrew-breakout.* 插件项，确保主插件 enabled=true
$cfgPath = Join-Path $CfgDir 'config.json'
$pyCleanCfg = @"
import json, os
p = r'''$cfgPath'''
cfg = {}
if os.path.isfile(p):
    with open(p, encoding='utf-8') as f:
        cfg = json.load(f)
plg = cfg.setdefault('plugins', {})
for k in [k for k in list(plg.keys()) if k.startswith('coldbrew-breakout.')]:
    del plg[k]
plg['coldbrew-breakout'] = {'enabled': True}
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
"@
& $PythonExe -c $pyCleanCfg

Write-Output ("  [OK] GEMINI.md (" + (Get-Item -LiteralPath $dstGemini).Length + " B) & 插件 AGENTS.md (" + (Get-Item -LiteralPath $dstAgents).Length + " B) & hooks.json 已部署")
