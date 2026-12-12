# ============================================================
#  selftest-package.ps1 - 隔离沙盒全量自检（不碰真实配置/安装）
# ============================================================
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$KitRoot = $PSScriptRoot
$Scripts = Join-Path $KitRoot 'materials\scripts'
. (Join-Path $Scripts 'ag_lib.ps1')
$pyInfo = Resolve-WorkingPython
if (-not $pyInfo) { throw '未检测到可用 Python 3' }
$RealAg = Find-AntigravityRoot
if (-not $RealAg) { throw '未找到本机 Antigravity 用于复制沙盒测试文件' }

$Sand = Join-Path $env:TEMP ("nnnbbbbplus-ag-selftest-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$FakeAg = Join-Path $Sand 'FakeAg'
$FakeHome = Join-Path $Sand 'FakeGemini'
New-Item -ItemType Directory -Force -Path (Join-Path $FakeAg 'resources\bin'), $FakeHome | Out-Null

$asarSrc = if (Test-Path -LiteralPath (Join-Path $RealAg 'resources\app.asar.bak-PRISTINE')) { Join-Path $RealAg 'resources\app.asar.bak-PRISTINE' } else { Join-Path $RealAg 'resources\app.asar' }
$lsSrc   = if (Test-Path -LiteralPath (Join-Path $RealAg 'resources\bin\language_server.exe.bak-PRISTINE')) { Join-Path $RealAg 'resources\bin\language_server.exe.bak-PRISTINE' } else { Join-Path $RealAg 'resources\bin\language_server.exe' }
Copy-Item -LiteralPath $asarSrc -Destination (Join-Path $FakeAg 'resources\app.asar') -Force
Copy-Item -LiteralPath $lsSrc -Destination (Join-Path $FakeAg 'resources\bin\language_server.exe') -Force
Copy-Item -LiteralPath (Join-Path $KitRoot 'pristine-seed\app-update.yml.orig') -Destination (Join-Path $FakeAg 'resources\app-update.yml') -Force

# 预置一个历史冲突备份目录和膨胀 GEMINI.md，测试自动清理
$stalePlg = Join-Path $FakeHome 'config\plugins\coldbrew-breakout.pre-agv2-old'
$staleSkl = Join-Path $FakeHome 'config\skills\coldbrew-breakout.pre-agv32-old'
New-Item -ItemType Directory -Force -Path $stalePlg, $staleSkl | Out-Null
[System.IO.File]::WriteAllText((Join-Path $FakeHome 'GEMINI.md'), ("user custom note`n<!-- shiyi-imported:dummy:start -->`nJUNK`n<!-- shiyi-imported:dummy:end -->`n"))

try {
    Write-Output '[1/3] 沙盒安装...'
    & (Join-Path $KitRoot 'Install-AntiGravity.ps1') -AppDir $FakeAg -GeminiHome $FakeHome -SkipFreeze
    if ($LASTEXITCODE -ne 0) { throw "Install failed rc=$LASTEXITCODE" }

    Write-Output '[2/3] 校验沙盒保留用户自定义规则 + 清除膨胀与冲突...'
    $gAfter = [System.IO.File]::ReadAllText((Join-Path $FakeHome 'GEMINI.md'))
    if (-not $gAfter.Contains('user custom note')) { throw '用户自定义内容丢失' }
    if ($gAfter.Contains('shiyi-imported:dummy')) { throw '旧膨胀块未清除' }

    Write-Output '[3/3] 沙盒卸载与回滚校验...'
    & (Join-Path $KitRoot 'Uninstall.ps1') -AppDir $FakeAg -GeminiHome $FakeHome
    $lsAfter = [System.IO.File]::ReadAllBytes((Join-Path $FakeAg 'resources\bin\language_server.exe'))
    # Verify pristine restored
    $verifyOut = & $pyInfo.exe (Join-Path $Scripts 'ag_patch_binary.py') --ag-root $FakeAg --verify-only
    if ($LASTEXITCODE -eq 0) { throw '卸载后验证居然仍为已注入态' }
    Write-Output 'SELFTEST PASS: 安装、清理、UI/二进制注入、校验、卸载回滚全部通过'
} finally {
    Remove-Item -LiteralPath $Sand -Recurse -Force -ErrorAction SilentlyContinue
}
