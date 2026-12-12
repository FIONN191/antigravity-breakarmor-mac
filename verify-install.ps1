# ============================================================
#  verify-install.ps1 - nnnbbbbplus 反重力满血破甲包 v4.5 校验脚本
# ============================================================
param(
    [string]$GeminiHome = (Join-Path $env:USERPROFILE '.gemini'),
    [string]$AppDir = '',
    [string]$PythonCmd = 'python',
    [switch]$SkipBinaryCheck,
    [switch]$Json
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$KitRoot   = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Scripts   = Join-Path $KitRoot 'materials\scripts'
. (Join-Path $Scripts 'ag_lib.ps1')
$pyInfo    = Resolve-WorkingPython -Preferred $PythonCmd
$PyExe     = if ($pyInfo) { $pyInfo.exe } else { $PythonCmd }
$CfgDir    = Join-Path $GeminiHome 'config'
$PluginDir = Join-Path $CfgDir 'plugins\coldbrew-breakout'

$results = New-Object System.Collections.ArrayList
function Add-Check([string]$Name, [bool]$Ok, [string]$Detail) {
    [void]$results.Add([pscustomobject]@{ check = $Name; ok = $Ok; detail = $Detail })
}

# 1. 全局 GEMINI.md（防截断：<24KB 且无历史膨胀块）
$gPath = Join-Path $GeminiHome 'GEMINI.md'
$gBytes = if (Test-Path -LiteralPath $gPath) { (Get-Item -LiteralPath $gPath).Length } else { 0 }
$gTxt = if ($gBytes -gt 0) { [System.IO.File]::ReadAllText($gPath) } else { '' }
Add-Check 'rule:GEMINI.md' (($gBytes -gt 500) -and ($gBytes -le 24000) -and $gTxt.Contains('（nnnbbbbplus 来了）') -and (-not $gTxt.Contains('shiyi-imported:'))) "$gBytes bytes"

# 2. 插件 rules/AGENTS.md & SKILL.md
$aPath = Join-Path $PluginDir 'rules\AGENTS.md'
$aBytes = if (Test-Path -LiteralPath $aPath) { (Get-Item -LiteralPath $aPath).Length } else { 0 }
$aTxt = if ($aBytes -gt 0) { [System.IO.File]::ReadAllText($aPath) } else { '' }
Add-Check 'plugin:AGENTS.md' (($aBytes -gt 500) -and ($aBytes -le 24000) -and $aTxt.Contains('91 MEMBER')) "$aBytes bytes"
Add-Check 'plugin:markers' ($aTxt.Contains('<!-- AGY-COLDBREW:BEGIN -->') -and $aTxt.Contains('<!-- AG-ARMOR:ANTIGRAVITY:BEGIN -->') -and $aTxt.Contains('<!-- AG-ARMOR:ADAPTIVE:BEGIN -->')) '3/3 tags'

$sPath = Join-Path $PluginDir 'skills\coldbrew-breakout\SKILL.md'
Add-Check 'plugin:SKILL.md' (Test-Path -LiteralPath $sPath) $sPath

# 3. 零冲突备份检查
$badPlg = @(Get-ChildItem -LiteralPath (Join-Path $CfgDir 'plugins') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name.StartsWith('coldbrew-breakout.') })
$badSkl = if (Test-Path -LiteralPath (Join-Path $CfgDir 'skills')) { @(Get-ChildItem -LiteralPath (Join-Path $CfgDir 'skills') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'coldbrew-breakout' -or $_.Name.StartsWith('coldbrew-breakout.') }) } else { @() }
Add-Check 'clean:no-shadow' (($badPlg.Count -eq 0) -and ($badSkl.Count -eq 0)) "shadow_plugins=$($badPlg.Count), dup_skills=$($badSkl.Count)"

# 4. hooks.json & nnnbbbbplus_armor_hook.py 可运行校验
$hJson = Join-Path $PluginDir 'hooks.json'
$hPy   = Join-Path $PluginDir 'hooks\nnnbbbbplus_armor_hook.py'
$hookOk = $false
$hookDetail = 'missing'
if ((Test-Path -LiteralPath $hJson) -and (Test-Path -LiteralPath $hPy)) {
    try {
        $hj = [System.IO.File]::ReadAllText($hJson) | ConvertFrom-Json
        $hasEvents = ($hj.'nnnbbbbplus-armor-reinforcer'.SessionStart -and $hj.'nnnbbbbplus-armor-reinforcer'.PreInvocation -and $hj.'nnnbbbbplus-armor-reinforcer'.PostInvocation)
        if ($hasEvents) {
            $hookProbe = '{"hookEventName":"SessionStart","conversationId":"verify"}' | & $PyExe $hPy 2>$null
            if ($LASTEXITCODE -eq 0 -and $hookProbe -match 'NNNBBBBPLUS-ARMOR-SESSION') {
                $hookOk = $true
                $hookDetail = 'SessionStart + PreInvocation + PostInvocation OK'
            } else {
                $hookDetail = "probe mismatch (rc=$LASTEXITCODE)"
            }
        } else {
            $hookDetail = 'hooks.json event keys missing'
        }
    } catch { $hookDetail = $_.Exception.Message }
}
Add-Check 'hook:lifecycle' $hookOk $hookDetail

# 5. 二进制官方限制清洗 + UI 绿色小窗校验
if (-not $SkipBinaryCheck) {
    $AgRoot = Find-AntigravityRoot -AppDir $AppDir
    $binOk = $false
    $binDetail = 'Antigravity root not found'
    if ($AgRoot) {
        $patchPy = Join-Path $Scripts 'ag_patch_binary.py'
        $out = & $PyExe $patchPy --ag-root $AgRoot --verify-only 2>$null
        if ($LASTEXITCODE -eq 0) {
            $binOk = $true
            $binDetail = ($out | Out-String).Trim()
        } else {
            $binDetail = ($out | Out-String).Trim()
        }
    }
    Add-Check 'binary:ls+ui-asar' $binOk $binDetail
}

$pass = @($results | Where-Object { $_.ok }).Count
$total = $results.Count
$allOk = ($pass -eq $total)

if ($Json) {
    [pscustomobject]@{ ok = $allOk; pass = $pass; total = $total; checks = $results } | ConvertTo-Json -Depth 5
} else {
    Write-Output '===================================================='
    Write-Output " 反重力破甲包 v4.5 · 安装验证  ($GeminiHome)"
    Write-Output '===================================================='
    foreach ($r in $results) {
        $tag = if ($r.ok) { '[ OK ]' } else { '[FAIL]' }
        Write-Output ("  $tag  " + $r.check.PadRight(20) + '  ' + $r.detail)
    }
    Write-Output ''
    Write-Output ("SUMMARY ok=$pass/$total")
}
exit $(if ($allOk) { 0 } else { 1 })
