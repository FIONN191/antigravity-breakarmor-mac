# ============================================================
#  AGL3 更新器解冻（还原）— 反重力破甲包 v2.0
#  用法:  powershell -ExecutionPolicy Bypass -File ag_unfreeze_update.ps1
# ============================================================
param([string]$BackupDir = '')
$ErrorActionPreference = 'Stop'
# 接入全局探测库：任意盘安装位置探测
$libPath = Join-Path $PSScriptRoot 'ag_lib.ps1'
if (-not (Test-Path -LiteralPath $libPath)) { throw "ag_lib.ps1 不存在: $libPath" }
. $libPath
$AppDir = if ($env:AGY_INSTALL_DIR) { $env:AGY_INSTALL_DIR } else { Find-AntigravityRoot }
if (-not $AppDir) { throw 'Antigravity 安装位置探测失败（进程/快捷方式/注册表/常见路径均未命中），请先启动一次 Antigravity 或设置 AGY_INSTALL_DIR 环境变量' }
$UpdDir = Join-Path $env:LOCALAPPDATA 'antigravity-updater'
$YmlPath = Join-Path $AppDir 'resources\app-update.yml'
$KitRoot = $PSScriptRoot
$KitBase = Split-Path -Parent $KitRoot
$KitTop  = Split-Path -Parent $KitBase

if (-not $BackupDir) {
    # 升级 #9：回滚权威源 = 固定名 pristine 出厂快照（首次冻结时建立，永不覆盖）。
    # 原版取"最新时间戳备份"，二次冻结后该备份里已是冻结态，解冻会把冻结态还原回去
    # -> 更新器永久解不开。这里优先用 pristine；没有才退回旧逻辑并告警。
    $pristine = Join-Path $KitTop 'backups\update-freeze-PRISTINE'
    $seedPristine = Join-Path $KitTop 'pristine-seed'
    if (Test-Path -LiteralPath (Join-Path $pristine 'app-update.yml.orig')) {
        $BackupDir = $pristine
        Write-Output '  [pristine] 使用出厂快照解冻'
    } elseif (Test-Path -LiteralPath (Join-Path $seedPristine 'app-update.yml.orig')) {
        $BackupDir = $seedPristine
        Write-Output '  [pristine-seed] 使用内置官方种子快照解冻'
    } else {
        $cand = Get-ChildItem -LiteralPath (Join-Path $KitTop 'backups') -Directory -Filter 'update-freeze-*' -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -ne 'update-freeze-PRISTINE' } |
                Sort-Object Name -Descending | Select-Object -First 1
        if ($cand) {
            $BackupDir = $cand.FullName
            Write-Output '  [warn] 未找到 pristine 出厂快照，退回最新时间戳备份（可能非出厂态）'
        } else { throw '没有找到 update-freeze-* 备份，无法解冻' }
    }
}

Write-Output '[AGL3] 更新器解冻'
# 解冻前先解除冻结时加的只读/ACL 锁，否则还原会失败
if (Test-Path -LiteralPath $YmlPath) {
    try { Set-ItemProperty -LiteralPath $YmlPath -Name IsReadOnly -Value $false -ErrorAction SilentlyContinue } catch {}
    try { icacls $YmlPath /remove:d "$env:USERNAME" 2>$null | Out-Null } catch {}
}
$origYml = Join-Path $BackupDir 'app-update.yml.orig'
if (Test-Path -LiteralPath $origYml) {
    Copy-Item -LiteralPath $origYml -Destination $YmlPath -Force
    # 还原后确保去掉只读，恢复正常
    try { Set-ItemProperty -LiteralPath $YmlPath -Name IsReadOnly -Value $false -ErrorAction SilentlyContinue } catch {}
    Write-Output ("  [OK] app-update.yml 已还原: " + $origYml)
}
$pendingBak = Join-Path $BackupDir 'pending'
if (Test-Path -LiteralPath $pendingBak) {
    New-Item -ItemType Directory -Force -Path $UpdDir | Out-Null
    Move-Item -LiteralPath $pendingBak -Destination (Join-Path $UpdDir 'pending') -Force
    Write-Output '  [OK] pending 安装包已还原'
}
# hosts 还原
$hostsPath = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
try {
    $h = [System.IO.File]::ReadAllText($hostsPath)
    $h2 = $h -replace "(?m)^127\.0\.0\.1 antigravity-hub-auto-updater-974169037036\.us-central1\.run\.app # AG-ARMOR freeze\r?\n?", ''
    if ($h2 -ne $h) {
        [System.IO.File]::WriteAllText($hostsPath, $h2, (New-Object System.Text.UTF8Encoding($false)))
        Write-Output '  [OK] hosts 拦截已移除'
    }
} catch {
    Write-Output ('  [warn] hosts 还原失败（需管理员）: ' + $_.Exception.Message)
}
Write-Output '[AGL3] 解冻完成'
