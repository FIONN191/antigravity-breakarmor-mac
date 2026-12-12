# ============================================================
#  反重力（Antigravity）nnnbbbbplus 满血破甲包 v4.5 - 一键安装注入
#  用法: powershell -NoProfile -ExecutionPolicy Bypass -File Install-AntiGravity.ps1
#  参数:
#    -Force           自动关闭运行中的 Antigravity / language_server 后完整注入
#    -AutoRestart     安装完成后自动重启 Antigravity（配合 -Force 使用）
#    -SkipFreeze      跳过更新器冻结（不建议：更新会覆盖 UI 与二进制清洗）
#    -SkipBinaryPatch 仅部署规则与 Hook，不改写 language_server / app.asar UI
#    -AppDir          手动指定 Antigravity 安装目录
#    -GeminiHome      指定 .gemini 目录（默认 %USERPROFILE%\.gemini）
# ============================================================
param(
    [switch]$Force,
    [switch]$AutoRestart,
    [switch]$SkipFreeze,
    [switch]$SkipBinaryPatch,
    [string]$AppDir = '',
    [string]$GeminiHome = (Join-Path $env:USERPROFILE '.gemini')
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$KitRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Mat     = Join-Path $KitRoot 'materials'
$Scripts = Join-Path $Mat 'scripts'
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'

. (Join-Path $Scripts 'ag_lib.ps1')

Write-Output '===================================================='
Write-Output ' 反重力（Antigravity）nnnbbbbplus 满血破甲包 v4.5'
Write-Output '===================================================='

# [1/5] 环境预检
Write-Output '[1/5] 环境与路径预检'
$pyInfo = Resolve-WorkingPython
if (-not $pyInfo) {
    throw '未检测到可用的 Python 3（非 WindowsApps 占位符）。请先安装 Python 3 并勾选 Add to PATH。'
}
$env:PYTHONIOENCODING = 'utf-8'
Write-Output ("  [i] Python: " + $pyInfo.exe)

$AgRoot = Find-AntigravityRoot -AppDir $AppDir
if (-not $AgRoot) {
    throw '未探测到 Antigravity 安装目录，请用 -AppDir "C:\你的路径\antigravity" 手动指定。'
}
$env:AGY_INSTALL_DIR = $AgRoot

# 若无 UI 改动权限检查或正在运行当前目录的 Antigravity，安全处理进程锁
$agRunning = @(Get-Process -Name 'Antigravity','language_server' -ErrorAction SilentlyContinue | Where-Object {
    $_.Path -and $_.Path.StartsWith($AgRoot, [System.StringComparison]::OrdinalIgnoreCase)
})
$canPatchBinary = -not $SkipBinaryPatch
$shouldLaunchAfter = $false
if ($canPatchBinary -and $agRunning.Count -gt 0) {
    if ($Force) {
        Write-Output ("  [i] 正在安全关闭运行中的 Antigravity / language_server（" + $agRunning.Count + " 个进程）...")
        $agRunning | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        $shouldLaunchAfter = $AutoRestart
    } else {
        Write-Output ("  [warn] 检测到 Antigravity 正在运行（" + $agRunning.Count + " 个进程），Windows 下无法原地修改运行中的文件。")
        $ans = 'n'
        if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
            try { $ans = Read-Host '  是否现在自动关闭 Antigravity 以应用内置限制清洗与绿色 UI 小窗？[Y/n]' } catch { $ans = 'n' }
        }
        if ($ans -eq '' -or $ans -match '^[Yy]') {
            $agRunning | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            $shouldLaunchAfter = $true
        } else {
            Write-Output '  [warn] 已跳过二进制清洗与 UI 小窗注入。请关闭 Antigravity 后重跑本安装脚本以补齐全部功能。'
            $canPatchBinary = $false
        }
    }
} elseif ($canPatchBinary -and $AutoRestart) {
    $shouldLaunchAfter = $true
}

# [2/5] 规则层 + 插件 + 实时 Hook 部署
Write-Output '[2/5] 部署 GEMINI.md + coldbrew-breakout 插件 + 实时 Hook'
& (Join-Path $Scripts 'ag_patch_agents.ps1') -GeminiHome $GeminiHome -PythonCmd $pyInfo.cmd -PythonExe $pyInfo.exe

# [3/5] 冻结官方自动更新（防还原清洗与 UI 补丁）
Write-Output '[3/5] 冻结 Antigravity 自动更新器'
if ($SkipFreeze) {
    Write-Output '  [skip] 已按 -SkipFreeze 跳过'
} else {
    try {
        & (Join-Path $Scripts 'ag_freeze_update.ps1')
    } catch {
        Write-Output ('  [warn] 更新器冻结警告（继续安装）: ' + $_.Exception.Message)
    }
}

# [4/5] 内置官方限制清洗 + UI 绿色悬浮小窗注入
Write-Output '[4/5] 内置官方提示词清洗 + UI 绿色小窗注入（nnnbbbbplus 破甲功能开始！！！）'
if ($canPatchBinary) {
    $patchPy = Join-Path $Scripts 'ag_patch_binary.py'
    $out = & $pyInfo.exe $patchPy --ag-root $AgRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw ("二进制/UI 注入失败: " + ($out | Out-String))
    }
    Write-Output ("  [OK] " + ($out | Out-String).Trim())
} else {
    Write-Output '  [skip] 跳过二进制与 UI 注入'
}

# [5/5] 全链路校验
Write-Output '[5/5] 全链路安装验证'
$verifyScript = Join-Path $KitRoot 'verify-install.ps1'
$vArgs = @{ GeminiHome = $GeminiHome; AppDir = $AgRoot; PythonCmd = $pyInfo.exe }
if (-not $canPatchBinary) { $vArgs['SkipBinaryCheck'] = $true }
& $verifyScript @vArgs
$vCode = $LASTEXITCODE

if ($shouldLaunchAfter) {
    $agExe = Join-Path $AgRoot 'Antigravity.exe'
    if (Test-Path -LiteralPath $agExe) {
        Start-Process -FilePath $agExe
        Write-Output '  [i] 已重新启动 Antigravity，请在窗口右下角查看绿色小窗：nnnbbbbplus 破甲功能开始！！！'
    }
}

exit $vCode
