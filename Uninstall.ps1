# ============================================================
#  反重力（Antigravity）nnnbbbbplus 破甲包 v4.5 - 完整卸载与还原
# ============================================================
param(
    [switch]$Force,
    [string]$AppDir = '',
    [string]$GeminiHome = (Join-Path $env:USERPROFILE '.gemini')
)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$KitRoot = $PSScriptRoot
$Scripts = Join-Path $KitRoot 'materials\scripts'
$CfgDir  = Join-Path $GeminiHome 'config'
$PluginDir = Join-Path $CfgDir 'plugins\coldbrew-breakout'

Write-Output '===================================================='
Write-Output ' 反重力破甲包 v4.5 · 卸载与还原'
Write-Output '===================================================='

. (Join-Path $Scripts 'ag_lib.ps1')
$pyInfo = Resolve-WorkingPython
$AgRoot = Find-AntigravityRoot -AppDir $AppDir

$agRunning = @(Get-Process -Name 'Antigravity','language_server' -ErrorAction SilentlyContinue | Where-Object {
    $AgRoot -and $_.Path -and $_.Path.StartsWith($AgRoot, [System.StringComparison]::OrdinalIgnoreCase)
})
if ($agRunning.Count -gt 0 -and $Force) {
    $agRunning | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

# 1) 还原 app.asar 与 language_server.exe
if ($AgRoot) {
    $env:AGY_INSTALL_DIR = $AgRoot
    $patchPy = Join-Path $Scripts 'ag_patch_binary.py'
    if ($pyInfo) {
        $out = & $pyInfo.exe $patchPy --ag-root $AgRoot --uninstall 2>&1
        Write-Output ("  [1/4] 二进制/UI 还原: " + ($out | Out-String).Trim())
    } else {
        Write-Output '  [warn] 未检测到可用 Python 3，无法自动调用还原器，请手动用 *.bak-PRISTINE 覆盖还原'
    }
    # 2) 解冻更新器
    $unfreeze = Join-Path $Scripts 'ag_unfreeze_update.ps1'
    if (Test-Path -LiteralPath $unfreeze) {
        try { & $unfreeze } catch { Write-Output ('  [2/4] 更新器解冻跳过: ' + $_.Exception.Message) }
    }
}

# 3) 剥离 GEMINI.md 受管块
$gPath = Join-Path $GeminiHome 'GEMINI.md'
if (Test-Path -LiteralPath $gPath) {
    $txt = [System.IO.File]::ReadAllText($gPath)
    foreach ($tag in @('FUSION-POJIA-V1', 'SHIYI-ANTIGRAVITY', 'AGY-COLDBREW', 'AG-ARMOR:ANTIGRAVITY', 'AG-ARMOR:ADAPTIVE')) {
        $esc = [regex]::Escape($tag)
        $txt = [regex]::Replace($txt, "(?s)\r?\n?<!--\s*$esc\s*:?\s*BEGIN\s*-->.*?<!--\s*$esc\s*:?\s*END\s*-->\r?\n?", "`n")
    }
    [System.IO.File]::WriteAllText($gPath, $txt.Trim() + $(if ($txt.Trim()) { "`n" } else { '' }), (New-Object System.Text.UTF8Encoding($false)))
    Write-Output '  [3/4] 已剥离 GEMINI.md 受管注入块'
}

# 4) 还原或移除插件
$pristine = Join-Path $CfgDir '_archive\coldbrew-breakout.pre-agv2-PRISTINE'
if (Test-Path -LiteralPath $PluginDir) {
    Remove-Item -LiteralPath $PluginDir -Recurse -Force -Confirm:$false -ErrorAction SilentlyContinue
}
if (Test-Path -LiteralPath $pristine) {
    Copy-Item -LiteralPath $pristine -Destination $PluginDir -Recurse -Force
    Write-Output '  [4/4] 已从 _archive PRISTINE 快照还原插件'
} else {
    Write-Output '  [4/4] 已移除 coldbrew-breakout 插件'
}

Write-Output 'DONE. 卸载完成。重启 Antigravity 即恢复原状。'
exit 0
